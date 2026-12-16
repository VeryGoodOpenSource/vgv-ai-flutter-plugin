#!/bin/bash
set -euo pipefail

# Read the hook payload from stdin
input=$(cat)

# Check jq availability
if ! command -v jq &>/dev/null; then
  echo "analyze hook: jq not found, skipping" >&2
  exit 0
fi

# Extract file path from the tool input
file_path=$(jq -r '.tool_input.file_path // empty' <<< "$input")

# Skip if no file path or not a Dart file
if [[ -z "$file_path" || "$file_path" != *.dart ]]; then
  exit 0
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=analysis-daemon-common.sh
source "$SCRIPT_DIR/analysis-daemon-common.sh"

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

# Apply the hook's contract to an analyzer result: exit 0 when the status is 0 (clean),
# otherwise print the output and exit 2, replacing it with a pub get instruction when the
# failure is only unresolved dependencies. The warm daemon and the cold `dart analyze`
# both funnel through here, so their exit codes and messages are identical.
report_and_exit() {
  local status="$1" output="$2" package_dir pub
  if [[ "$status" == 0 ]]; then
    exit 0
  fi
  # Without resolved dependencies every package: import fails with uri_does_not_exist, and
  # the errors that follow from those imports are just as misleading, so the whole output
  # is replaced. Failures with no such error pass through, since pub get would not fix them.
  if [[ "$output" == *uri_does_not_exist* ]] && package_dir=$(unresolved_package_dir "$file_path"); then
    pub="dart"
    grep -Eq '^[^#]*sdk:[[:space:]]*["'\'']?flutter' "$package_dir/pubspec.yaml" && pub="flutter"
    echo "analyze hook: dependencies are not resolved for the package at $package_dir (no .dart_tool/package_config.json)." >&2
    echo "Run \`$pub pub get\` in that directory, then run \`dart analyze\` on $file_path to check it." >&2
    exit 2
  fi
  echo "$output" >&2
  exit 2
}

# Try the warm analysis daemon. On success this exits via report_and_exit; on any problem
# it returns so the cold `dart analyze` fallback below runs. The fallback keeps the hook no
# slower or stricter than before whenever the daemon is unavailable, so a broken daemon can
# never make the hook worse than the status quo. VGV_ANALYZE_DAEMON=0 skips it entirely.
try_daemon() {
  [[ "${VGV_ANALYZE_DAEMON:-1}" == "0" ]] && return 1
  command -v curl &>/dev/null || return 1

  local root reg
  root=$(resolve_project_root "$file_path") || return 1
  reg=$(daemon_registry_file "$root")

  if [[ -f "$reg" ]] && daemon_healthy "$reg"; then
    local out status
    if out=$(daemon_analyze "$reg" "$file_path"); then
      status=0
    else
      status=$?
    fi
    case "$status" in
      0) report_and_exit 0 "" ;;
      2) report_and_exit 2 "$out" ;;
      *) return 1 ;; # could not use the daemon this time
    esac
  fi

  # No healthy daemon: start one in the background for later edits of this root, then fall
  # back to a cold analyze for this call so the session still gets a signal now.
  daemon_spawn "$root"
  return 1
}

try_daemon || true

# Fallback: cold `dart analyze` on the single file.
if output=$(dart analyze "$file_path" 2>&1); then
  report_and_exit 0 ""
else
  report_and_exit "$?" "$output"
fi
