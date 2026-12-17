#!/bin/bash
# Analyze the Dart files changed in a turn, once, when the turn ends.
#
# PostToolUse (Edit/Write): records the edited .dart file in a per-session list and exits 0.
#   No Dart VM starts, so an edit costs only this script.
# Stop: runs one `dart analyze` over every recorded file that still exists. Clean output
#   clears the list and lets Claude stop. Issues exit 2, so Claude keeps working on them.
#
# A turn with ten edits pays for one analyzer start instead of ten, and a project whose
# analysis takes longer than a per-edit timeout still gets a result.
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
  echo "analyze hook: jq not found, skipping" >&2
  exit 0
fi

event=$(jq -r '.hook_event_name // empty' <<< "$input")
session=$(jq -r '.session_id // empty' <<< "$input")
session=${session//[^A-Za-z0-9_-]/_}
session=${session:-default}

# Keep the session list in a per-user cache, not a world-writable /tmp subtree: on Linux
# TMPDIR is usually unset, so a shared /tmp/vgv-ai-flutter-plugin would let another user
# pre-create it and plant a <session>.last symlink the printf below would follow.
state_dir="${XDG_CACHE_HOME:-$HOME/.cache}"
state_dir="${state_dir%/}/vgv-ai-flutter-plugin/analyze"
# The session names the directory, never a file: the plugin directory refuses a write to
# a file whose name is built at run time.
session_dir="$state_dir/$session"
list_file="$session_dir/files"
# The output of the last blocking run, so a stop that already sent it can end the turn.
last_file="$session_dir/last"

# Prints the directory of the package that holds $1 when its dependencies are not
# resolved, and fails otherwise. The package is the nearest directory with a
# pubspec.yaml; it is resolved when it has its own .dart_tool/package_config.json,
# or, for a pub workspace member (resolution: workspace), when a directory above it
# does, which is where the workspace root keeps it. A file with no pubspec.yaml above
# it is not in a package, and pub get cannot help it.
unresolved_package_dir() {
  local dir package_dir
  dir=$(CDPATH='' cd -- "$(dirname -- "$1")" 2>/dev/null && pwd) || return 1
  while [[ ! -f "$dir/pubspec.yaml" ]]; do
    [[ "$dir" == "/" ]] && return 1
    dir=$(dirname -- "$dir")
  done
  package_dir="$dir"
  [[ -f "$package_dir/.dart_tool/package_config.json" ]] && return 1
  if grep -Eq '^resolution:[[:space:]]*["'\'']?workspace' "$package_dir/pubspec.yaml"; then
    while [[ "$dir" != "/" ]]; do
      dir=$(dirname -- "$dir")
      [[ -f "$dir/.dart_tool/package_config.json" ]] && return 1
    done
  fi
  echo "$package_dir"
}

record_edit() {
  local file_path dir
  file_path=$(jq -r '.tool_input.file_path // empty' <<< "$input")
  # Skip if no file path or not a Dart file
  if [[ -z "$file_path" || "$file_path" != *.dart ]]; then
    return
  fi
  # Store an absolute path, since Stop may run from another directory.
  if dir=$(CDPATH='' cd -- "$(dirname -- "$file_path")" 2>/dev/null && pwd); then
    file_path="$dir/${file_path##*/}"
  fi
  (umask 077 && mkdir -p "$session_dir")
  grep -qxF -- "$file_path" "$list_file" 2>/dev/null || printf '%s\n' "$file_path" >> "$list_file"
}

clear_state() { rm -f "$list_file" "$last_file"; }

analyze_turn() {
  [[ -f "$list_file" ]] || exit 0

  local files=() file
  while IFS= read -r file; do
    # A file deleted after its edit has nothing left to analyze.
    [[ -f "$file" ]] && files+=("$file")
  done < "$list_file"
  if [[ ${#files[@]} -eq 0 ]]; then
    clear_state
    exit 0
  fi

  # Resolving dart belongs here, not on the PostToolUse path: recording an edit needs no
  # SDK, so an edit made before the SDK is on PATH (e.g. a cloud session before
  # /opt/flutter is installed) must still be recorded. Skip, rather than block, when dart
  # cannot be found: the files are already recorded, and the list is left in place so a
  # later turn can analyze them once the SDK is available.
  local dart_bin
  if ! dart_bin=$(resolve_dart); then
    echo "analyze hook: dart not found on PATH, in \$FLUTTER_ROOT/bin, or /opt/flutter/bin, skipping" >&2
    exit 0
  fi

  local output status=0
  output=$("$dart_bin" analyze "${files[@]}" 2>&1) || status=$?
  if [[ "$status" == 0 ]]; then
    clear_state
    exit 0
  fi

  # Claude already saw this exact output and stopped again without changing it, so
  # blocking once more would loop. End the turn and start the next one clean.
  if [[ "$(jq -r '.stop_hook_active // false' <<< "$input")" == "true" && -f "$last_file" &&
        "$(cat "$last_file")" == "$output" ]]; then
    clear_state
    exit 0
  fi
  printf '%s' "$output" > "$last_file"

  # Without resolved dependencies every package: import fails with
  # uri_does_not_exist, and the errors that follow from those imports are just as
  # misleading, so those packages' output is replaced with pub get guidance.
  # Failures with no such error pass through, since pub get would not fix them.
  if [[ "$output" == *uri_does_not_exist* ]]; then
    local package_dir packages=() resolved_files=() pub reported=""
    for file in "${files[@]}"; do
      if package_dir=$(unresolved_package_dir "$file"); then
        [[ "$reported" == *"|$package_dir|"* ]] && continue
        reported+="|$package_dir|"
        packages+=("$package_dir")
      else
        # The file's package is resolved, so its own analyzer output is real and
        # pub get would not change it.
        resolved_files+=("$file")
      fi
    done
    if [[ ${#packages[@]} -gt 0 ]]; then
      # The combined run mixed the unresolved packages' noise with real errors in
      # the resolved files. Re-analyze the resolved files alone so those errors are
      # not hidden behind an unrelated package's missing dependencies, then point at
      # the packages pub get would fix.
      if [[ ${#resolved_files[@]} -gt 0 ]]; then
        local resolved_output resolved_status=0
        resolved_output=$("$dart_bin" analyze "${resolved_files[@]}" 2>&1) || resolved_status=$?
        if [[ "$resolved_status" != 0 ]]; then
          echo "analyze hook: \`dart analyze\` found issues in the Dart files changed this turn:" >&2
          echo "$resolved_output" >&2
        fi
      fi
      for package_dir in "${packages[@]}"; do
        pub="dart"
        grep -Eq '^[^#]*sdk:[[:space:]]*["'\'']?flutter' "$package_dir/pubspec.yaml" && pub="flutter"
        echo "analyze hook: dependencies are not resolved for the package at $package_dir (no .dart_tool/package_config.json)." >&2
        echo "Run \`$pub pub get\` in that directory, then run \`dart analyze $package_dir\` to check it." >&2
      done
      exit 2
    fi
  fi

  echo "analyze hook: \`dart analyze\` found issues in the Dart files changed this turn:" >&2
  echo "$output" >&2
  exit 2
}

case "$event" in
  PostToolUse) record_edit ;;
  Stop) analyze_turn ;;
esac
exit 0
