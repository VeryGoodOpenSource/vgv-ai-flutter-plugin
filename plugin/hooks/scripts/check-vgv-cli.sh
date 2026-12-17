#!/bin/bash
# PreToolUse hook: gate Very Good CLI MCP tool calls.
# When the CLI is missing or too old, deny with an install/upgrade message instead of
# letting the call fail silently. Otherwise stand aside: Claude Code's permission rules
# decide, as for any other MCP tool. This hook only ever denies.

if ! command -v jq &>/dev/null; then
  echo "jq is required for check-vgv-cli hook but not found" >&2
  exit 1
fi

# Sourced by its ${CLAUDE_PLUGIN_ROOT} path, never one computed from this script's place:
# the plugin directory refuses a hook that loads a file it cannot name. Claude Code sets
# the variable; the tests run this script directly, so it defaults to the plugin folder.
CLAUDE_PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
source "${CLAUDE_PLUGIN_ROOT}/hooks/scripts/vgv-cli-common.sh"

INPUT=$(cat)
TOOL_NAME=$(echo "$INPUT" | jq -r '.tool_name // empty')

# The hooks.json matcher is not a guarantee. Hosts name MCP tools differently and do not
# all treat a non-matching matcher as exclusionary, so this hook can be handed a tool it
# knows nothing about. Confirm the caller really is a Very Good CLI tool before deciding;
# anything else is none of this hook's business.
if ! is_vgv_cli_tool "$TOOL_NAME"; then
  exit 0
fi

# This hook probes the CLI in its own environment, which is only the right machine to judge
# when the tool runs here too. A Very Good CLI tool reached through a claude.ai connector, or
# on the user's own computer from a Claude cloud session, runs on another machine, so
# checking for the CLI in this container would judge the wrong machine. Stand aside and
# leave the decision to the machine that actually runs the call.
if runs_on_another_machine "$TOOL_NAME"; then
  exit 0
fi

cli_status=$(check_vgv_cli)
case "$cli_status" in
  not_installed)
    deny "Very Good CLI is not installed. This tool requires Very Good CLI >= ${MIN_VERSION}. Install with: dart pub global activate very_good_cli"
    ;;
  outdated:*)
    version="${cli_status#outdated:}"
    deny "Very Good CLI ${version} is too old. This tool requires Very Good CLI >= ${MIN_VERSION}. Update with: dart pub global activate very_good_cli"
    ;;
  dart_missing | unverifiable)
    # Inconclusive, for either reason. Stand aside rather than deny a genuine call on an
    # inconclusive check; normal permission handling applies.
    exit 0
    ;;
esac

# Version OK. Stand aside and leave the call to Claude Code's permission rules: the user
# confirms Very Good CLI tools once, or the active skill or the user's permission settings
# already grant them (see the plugin README).
exit 0
