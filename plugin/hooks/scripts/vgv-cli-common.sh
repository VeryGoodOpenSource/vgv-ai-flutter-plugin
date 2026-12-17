#!/bin/bash
# Shared helpers for Very Good CLI version checks and hook deny responses.

MIN_VERSION="1.6.0"
MIN_MAJOR=1
MIN_MINOR=6
MIN_PATCH=0

# Refuse the tool call with a reason. The only decision these hooks ever print: the plugin
# directory refuses a PreToolUse hook that can let a call through, and confirms that this
# one cannot by reading a single command that prints the whole answer. Keep it one jq call
# with no backslash escapes, and never add a second decision.
deny() {
  jq -n --arg reason "$1" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: $reason
    }
  }'
  exit 0
}

# Emit a one-line note for the session and stand aside. Unlike deny(), this prints no
# permissionDecision, so it never approves a call: Claude Code's normal permission handling
# still runs, and the note is added to the model's context as additionalContext. Used when a
# blocked CLI command has to be let through because the MCP tool the denial points to is not
# running, so the model learns why the shell command was allowed rather than redirected.
note_and_allow() {
  jq -n --arg context "$1" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      additionalContext: $context
    }
  }'
  exit 0
}

# True when the Very Good CLI MCP server is running in this environment. Claude Code
# launches it from .mcp.json as `very_good mcp`, a long-lived child process that lasts the
# session. When the Dart SDK did not exist at session start -- a Claude cloud session that
# installs it later -- the server never started, so the MCP tool a CLI denial would point to
# does not exist and the shell command is the only way to run tests or create a project.
#
# Detected from the process table, not a marker file: the plugin ships no launcher script to
# write one (#214 is closed and will not be implemented), and the hook payload for a Bash
# call does not carry the session's MCP server list. Positive evidence of the process is the
# only thing that counts as running; being unable to probe (no pgrep and no ps) reads as not
# running, so a blocked command is let through rather than sent to a tool that may not exist.
vgv_cli_server_running() {
  if command -v pgrep &>/dev/null; then
    # pgrep matches its ERE against each process's full argv and excludes itself, so an
    # absolute path to the shim (~/.pub-cache/bin/very_good mcp) still counts.
    pgrep -f 'very_good.* mcp' &>/dev/null && return 0
    return 1
  fi
  if command -v ps &>/dev/null; then
    # The [v] keeps grep from matching its own command line in the ps output.
    ps ax 2>/dev/null | grep -Eq '[v]ery_good.* mcp' && return 0
    return 1
  fi
  return 1
}

# True when the tool name identifies a Very Good CLI MCP tool. Claude Code names MCP
# tools mcp__<server>__<tool>, and mcp__plugin_<plugin>_<server>__<tool> when the plugin
# is installed from a marketplace; both carry the server segment this matches on.
is_vgv_cli_tool() {
  case "$1" in
    *very-good-cli*) return 0 ;;
    *) return 1 ;;
  esac
}

# True when the tool runs on another machine rather than on a server launched in this
# environment. Two prefixes mark that: mcp__claude_ai_<server>__<tool> for a claude.ai
# connector, which runs on the machine behind the connector, and
# mcp__remote-devices__<server>__<tool> for a tool on the user's own computer reached from a
# Claude cloud session. A local CLI probe would then judge the wrong machine, so the version
# gate stands aside for these and lets the machine that actually runs the tool decide.
runs_on_another_machine() {
  case "$1" in
    mcp__claude_ai_* | mcp__remote-devices__*) return 0 ;;
    *) return 1 ;;
  esac
}

# True when the tool name identifies the host's shell tool. Claude Code calls it Bash,
# Cursor calls it Shell.
is_shell_tool() {
  case "$1" in
    Bash | Shell) return 0 ;;
    *) return 1 ;;
  esac
}

# Find very_good. `dart pub global activate` installs it to ~/.pub-cache/bin, which an
# interactive shell adds to PATH but a hook subprocess does not necessarily inherit, so
# fall back to the pub-cache location before giving up. It puts that directory on PATH
# rather than printing a path, so very_good runs by name: the plugin directory refuses a
# program run through a variable. Call it directly, not in $( ).
find_vgv_cli() {
  command -v very_good &>/dev/null && return 0
  local dir="${PUB_CACHE:-$HOME/.pub-cache}/bin"
  [ -x "$dir/very_good" ] || return 1
  PATH="$dir:$PATH"
}

# Resolve the dart executable. A hook subprocess does not inherit an interactive shell's
# PATH, and in some environments the Dart SDK lands after the session starts: Claude cloud
# sessions install Flutter to /opt/flutter, and each shell command sets its own PATH. Look
# on PATH first, then under $FLUTTER_ROOT/bin, then /opt/flutter/bin. Prints the path to
# dart and returns 0, or returns 1 when none of them has it.
resolve_dart() {
  if command -v dart &>/dev/null; then
    command -v dart
    return 0
  fi
  local candidate
  for candidate in "${FLUTTER_ROOT:+$FLUTTER_ROOT/bin/dart}" "/opt/flutter/bin/dart"; do
    if [ -n "$candidate" ] && [ -x "$candidate" ]; then
      echo "$candidate"
      return 0
    fi
  done
  return 1
}

# Check Very Good CLI availability and version.
# Returns: "ok", "not_installed", "outdated:<version>", "dart_missing", or "unverifiable".
#
# The last two both mean the version could not be read, so callers must not report
# either as "not installed". dart_missing is a PATH without dart, which the very_good
# shim needs to exec at all; unverifiable is dart present and the version still empty.
check_vgv_cli() {
  if ! find_vgv_cli; then
    echo "not_installed"
    return
  fi
  # A stale snapshot sends the shim through `dart pub global run`, which prints pub's
  # chatter to stdout ahead of the version, so the match must look past the first line.
  # Anchoring keeps a version-shaped fragment of a path in that chatter from winning.
  VERSION=$(very_good --version 2>/dev/null | grep -m1 -oE '^[0-9]+[.][0-9]+[.][0-9]+$')
  if [ -z "$VERSION" ]; then
    # Blaming PATH for every unreadable version sends users to edit profiles that were
    # never at fault, so only say that when dart really is absent.
    if command -v dart &>/dev/null; then
      echo "unverifiable"
    else
      echo "dart_missing"
    fi
    return
  fi
  IFS='.' read -r MAJOR MINOR PATCH <<< "$VERSION"
  if [ "$MAJOR" -lt "$MIN_MAJOR" ] 2>/dev/null ||
     { [ "$MAJOR" -eq "$MIN_MAJOR" ] && [ "$MINOR" -lt "$MIN_MINOR" ]; } 2>/dev/null ||
     { [ "$MAJOR" -eq "$MIN_MAJOR" ] && [ "$MINOR" -eq "$MIN_MINOR" ] && [ "$PATCH" -lt "$MIN_PATCH" ]; } 2>/dev/null; then
    echo "outdated:$VERSION"
    return
  fi
  echo "ok"
}
