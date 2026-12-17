#!/bin/bash
# PreToolUse hook: deny shell calls to CLI commands the MCP tools cover.
# To block another command, add a hint line below and a test case.

# Fail loudly rather than stand aside: a missing tool here would let every shell call
# through unchecked, and silently. Each tool is named literally: the plugin directory
# cannot tell which program `command -v "$tool"` looks up, and refuses the script for it.
if ! command -v jq &>/dev/null; then
  echo "jq is required for block-cli-workarounds hook but not found" >&2
  exit 1
fi
if ! command -v tr &>/dev/null; then
  echo "tr is required for block-cli-workarounds hook but not found" >&2
  exit 1
fi

# Sourced by its ${CLAUDE_PLUGIN_ROOT} path, never one computed from this script's place:
# the plugin directory refuses a hook that loads a file it cannot name. Claude Code sets
# the variable; the tests run this script directly, so it defaults to the plugin folder.
CLAUDE_PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
source "${CLAUDE_PLUGIN_ROOT}/hooks/scripts/vgv-cli-common.sh"

INPUT=$(cat)
TOOL_NAME=$(echo "$INPUT" | jq -r '.tool_name // empty')

# Only shell commands are this hook's business. Filtering on .tool_input.command alone
# keys on a field name rather than the caller's identity, so an unrelated MCP tool that
# happens to take a `command` argument can reach this hook and be denied on a host that
# does not apply the hooks.json matcher. When a host sends no tool_name at all, fall
# through to the command check rather than silently dropping enforcement.
if [ -n "$TOOL_NAME" ] && ! is_shell_tool "$TOOL_NAME"; then
  exit 0
fi

COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

if [ -z "$COMMAND" ]; then
  exit 0
fi

# A deny refuses the whole shell call, so a command chained before or after the blocked
# one (`edit-a-file && dart test`) never runs either. Without saying so, the agent
# assumes the chained command's side effect happened and carries on without it.
WHOLE_CALL_REFUSED="This whole shell call was refused, so none of it ran: run any other commands it chained in a call of their own."

# #60 and #147 were both reports of a denial naming an action the operator never took.
# Saying where the match can come from turns a surprising denial into a legible one.
# Deliberately not phrased as "quote it and it will pass": `"flutter" test` still runs
# the command, so printing that remedy would hand out a bypass with every denial.
PAIR_MAY_BE_AN_ARGUMENT="The match is on an adjacent command and subcommand anywhere in the call, so an argument that reads like one is refused too."

# Deny with a reason that fits the CLI status.
deny_with_cli_check() {
  local mcp_hint="$1" matched="$2"
  local cli_status reason
  cli_status=$(check_vgv_cli)
  case "$cli_status" in
    not_installed)
      reason="Very Good CLI is required but was not found. Install with: dart pub global activate very_good_cli."
      ;;
    outdated:*)
      reason="Very Good CLI ${cli_status#outdated:} is too old (requires >= ${MIN_VERSION}). Update with: dart pub global activate very_good_cli."
      ;;
    dart_missing)
      # Redirecting to the MCP tool here would be a dead end: the server starts through
      # the same very_good shim, which cannot exec dart from this PATH either.
      reason="Very Good CLI was found but could not run: dart is not on the PATH available to hooks, so the very_good_cli MCP server cannot start either. Put the Dart SDK bin directory on the PATH your login shell always exports, or start Claude Code from a shell where dart already resolves, then begin a new session."
      ;;
    unverifiable)
      # dart resolves, so the server is not a dead end. Redirect as usual, and say how
      # to clear a stale snapshot if the tool does turn out to be the thing failing.
      reason="$mcp_hint If that tool fails (for example with 'Invalid SDK hash'), the Dart SDK most likely changed under the installed Very Good CLI: run 'very_good --version' once in a terminal to rebuild it, then reconnect the server with /mcp."
      ;;
    *)
      reason="$mcp_hint"
      ;;
  esac
  deny "$reason $WHOLE_CALL_REFUSED Matched: $matched. $PAIR_MAY_BE_AN_ARGUMENT"
}

# --- matching ----------------------------------------------------------------

# Prints the first "<command> <subcommand>" pair the MCP tools cover, or nothing.
# The command is matched on its basename, so /usr/local/bin/flutter counts as flutter
# and wrappers (fvm, melos, sudo, timeout) need no list of their own.
blocked_pair() {
  local -a words
  local line i pair

  # tr, not ${1//$OPERATOR/ }: bash 3.2 runs a bracket-class // over a long string in
  # quadratic time, which costs seconds on a command a few kilobytes long. Operators
  # become line breaks, and a pair is only ever read within one line, so no pair can
  # bridge the operator that separates two commands.
  while IFS= read -r line || [ -n "$line" ]; do   # the last line carries no newline
    read -ra words <<< "$line"

    for ((i = 0; i < ${#words[@]} - 1; i++)); do
      pair="${words[i]##*/} ${words[i + 1]}"

      case "$pair" in
        "flutter test" | "dart test" | "flutter create" | "dart create" | \
        "very_good dart" | "very_good test" | "very_good create" | "very_good packages")
          printf '%s' "$pair"
          return 0
          ;;
      esac

      if [ "$pair" = "dart run" ]; then
        case "${words[i + 2]}" in
          test | test/*)
            printf '%s' "dart run test"
            return 0
            ;;
        esac
      fi
    done
  done < <(printf '%s' "$1" | tr ';&|(){}`' '\n')

  return 1
}

hint_for() {
  case "$1" in
    "flutter test" | "dart test" | "dart run test")
      printf '%s' "Do not use 'flutter test' or 'dart test'. Use the very_good_cli MCP 'test' tool instead." ;;
    "flutter create" | "dart create")
      printf '%s' "Do not use 'flutter create' or 'dart create'. Use the very_good_cli MCP 'create' tool instead." ;;
    # Scanning left to right reaches this before the `dart test` inside it, so the
    # denial names the command that was actually run. `very_good dart` has one subcommand.
    "very_good dart")
      printf '%s' "Do not use 'very_good dart test' via shell. Use the very_good_cli MCP 'test' tool instead." ;;
    "very_good test")
      printf '%s' "Do not use 'very_good test' via shell. Use the very_good_cli MCP 'test' tool instead." ;;
    "very_good create")
      printf '%s' "Do not use 'very_good create' via shell. Use the very_good_cli MCP 'create' tool instead." ;;
    "very_good packages")
      printf '%s' "Do not use 'very_good packages' via shell. Use the very_good_cli MCP 'packages_get' or 'packages_check_licenses' tool instead." ;;
  esac
}

PAIR=$(blocked_pair "$COMMAND")

if [ -n "$PAIR" ]; then
  # Only deny when the very_good_cli MCP server is actually running. A denial sends the
  # agent to that server's MCP tool, so in a session where the server never started (a
  # Claude cloud session that installs the Dart SDK after startup) it would point at a tool
  # that does not exist; the agent then hides the command in a wrapper script the hook never
  # sees and loses the tool's timeouts and coverage arguments. With the server down, let the
  # command through with a one-line note instead.
  if vgv_cli_server_running; then
    deny_with_cli_check "$(hint_for "$PAIR")" "$PAIR"
  fi
  note_and_allow "The very_good_cli MCP server is not running in this session, so '$PAIR' was allowed to run directly. Once the server is running (reconnect it with /mcp), prefer the MCP tool, which applies the standard timeouts and coverage arguments: $(hint_for "$PAIR")"
fi

exit 0
