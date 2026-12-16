#!/bin/bash
# SessionStart hook: warm the Dart analysis daemon for the project directory so the first
# edit of the session is already fast. The one-time startup cost (about one cold
# `dart analyze`) moves here, off the first edit's critical path.
#
# Best-effort and non-blocking: it spawns the daemon detached and returns immediately,
# prints nothing, and always exits 0. VGV_ANALYZE_DAEMON=0 disables it.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=analysis-daemon-common.sh
source "$SCRIPT_DIR/analysis-daemon-common.sh"

[[ "${VGV_ANALYZE_DAEMON:-1}" == "0" ]] && exit 0

project="${CLAUDE_PROJECT_DIR:-$PWD}"

# Only warm when the project directory anchors a Dart package; otherwise there is nothing
# for the daemon to analyze and a cold `dart analyze` is never run anyway.
if [[ -f "$project/pubspec.yaml" ]]; then
  if root=$(resolve_project_root "$project/pubspec.yaml"); then
    reg=$(daemon_registry_file "$root")
    # A daemon from another session on this root may already be warm.
    if [[ -f "$reg" ]] && command -v curl >/dev/null 2>&1 && daemon_healthy "$reg"; then
      exit 0
    fi
    daemon_spawn "$root"
  fi
fi

exit 0
