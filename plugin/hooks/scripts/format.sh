#!/bin/bash
set -euo pipefail

# Sourced by its ${CLAUDE_PLUGIN_ROOT} path, never one computed from this script's place:
# the plugin directory refuses a hook that loads a file it cannot name. Claude Code sets
# the variable; the tests run this script directly, so it defaults to the plugin folder.
CLAUDE_PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
source "${CLAUDE_PLUGIN_ROOT}/hooks/scripts/vgv-cli-common.sh"

# Read the hook payload from stdin
input=$(cat)

# Check jq availability
if ! command -v jq &>/dev/null; then
  echo "format hook: jq not found, skipping" >&2
  exit 0
fi

# Extract file path from the tool input
file_path=$(jq -r '.tool_input.file_path // empty' <<< "$input")

# Skip if no file path or not a Dart file
if [[ -z "$file_path" || "$file_path" != *.dart ]]; then
  exit 0
fi

# Skip when dart cannot be found so a missing SDK is not silently swallowed: say why, then
# exit 0 (non-blocking) like every other path through this hook.
if ! dart_bin=$(resolve_dart); then
  echo "format hook: dart not found on PATH, in \$FLUTTER_ROOT/bin, or /opt/flutter/bin, skipping" >&2
  exit 0
fi

# Run dart format on the single file (auto-fix, always exit 0)
"$dart_bin" format "$file_path" &>/dev/null || true