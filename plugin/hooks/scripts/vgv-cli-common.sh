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

# Add a one-line note to Claude's context without deciding the call. This carries no
# permissionDecision, so it never approves anything — the plugin directory refuses a
# PreToolUse hook that can let a call through, and standing aside here leaves the host's
# normal permission handling to decide. Use it to explain a call the hook chose not to
# deny, never as a second decision.
inform() {
  jq -n --arg ctx "$1" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      additionalContext: $ctx
    }
  }'
  exit 0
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

# True when the tool name identifies the host's shell tool. Claude Code calls it Bash,
# Cursor calls it Shell.
is_shell_tool() {
  case "$1" in
    Bash | Shell) return 0 ;;
    *) return 1 ;;
  esac
}

# --- MCP server running markers ----------------------------------------------
#
# Each MCP server's launcher (plugin/mcp/<server>.sh, see #214) records that its
# server started by writing a marker file whose first line is the server process
# PID. A hook can then tell whether the MCP tool it would redirect to actually
# exists: in a session where the SDK was installed after startup (for example a
# Claude cloud session), the server never launched, so no marker is written and the
# hook must let the equivalent CLI command through rather than point at a tool that
# is not there. The launcher and the hooks compute the same path from this file so
# the contract lives in one place; VGV_MCP_MARKER_DIR overrides the directory (the
# hook tests set it).
mcp_marker_dir() {
  printf '%s' "${VGV_MCP_MARKER_DIR:-${TMPDIR:-/tmp}/vgv-ai-flutter-plugin/mcp}"
}

mcp_marker_file() {
  printf '%s/%s.running' "$(mcp_marker_dir)" "$1"
}

# True when server "$1"'s launcher recorded it as running and that process is still
# alive. A marker left behind by a dead session names a PID that no longer resolves,
# so kill -0 fails and the server reads as not running — a stale marker never keeps a
# command blocked.
mcp_server_running() {
  local marker pid
  marker=$(mcp_marker_file "$1")
  [ -f "$marker" ] || return 1
  IFS= read -r pid < "$marker" 2>/dev/null || return 1
  case "$pid" in
    '' | *[!0-9]*) return 1 ;;   # no PID recorded: treat as not running
  esac
  kill -0 "$pid" 2>/dev/null
}

# Resolve the very_good binary. `dart pub global activate` installs it to
# ~/.pub-cache/bin, which an interactive shell adds to PATH but a hook subprocess does
# not necessarily inherit, so fall back to the pub-cache location before giving up.
resolve_vgv_bin() {
  if command -v very_good &>/dev/null; then
    command -v very_good
    return 0
  fi
  local fallback="${PUB_CACHE:-$HOME/.pub-cache}/bin/very_good"
  if [ -x "$fallback" ]; then
    echo "$fallback"
    return 0
  fi
  return 1
}

# Check Very Good CLI availability and version.
# Returns: "ok", "not_installed", "outdated:<version>", "dart_missing", or "unverifiable".
#
# The last two both mean the version could not be read, so callers must not report
# either as "not installed". dart_missing is a PATH without dart, which the very_good
# shim needs to exec at all; unverifiable is dart present and the version still empty.
check_vgv_cli() {
  local vgv_bin
  if ! vgv_bin=$(resolve_vgv_bin); then
    echo "not_installed"
    return
  fi
  # A stale snapshot sends the shim through `dart pub global run`, which prints pub's
  # chatter to stdout ahead of the version, so the match must look past the first line.
  # Anchoring keeps a version-shaped fragment of a path in that chatter from winning.
  VERSION=$("$vgv_bin" --version 2>/dev/null | grep -m1 -oE '^[0-9]+[.][0-9]+[.][0-9]+$')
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
