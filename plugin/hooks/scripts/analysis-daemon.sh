#!/bin/bash
# Compile the analysis daemon for the active Dart SDK (once) and run it for a project root.
# Launched detached by daemon_spawn in analysis-daemon-common.sh. Best-effort: exits 0
# quietly on any failure, since the analyze hook falls back to `dart analyze`.
#
# Usage: analysis-daemon.sh <project-root> <registry-file>
set -uo pipefail

root="${1:-}"
registry="${2:-}"
[[ -n "$root" && -n "$registry" ]] || exit 0
command -v dart >/dev/null 2>&1 || exit 0

version=$(dart --version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
[[ -n "$version" ]] || exit 0

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
src="$SCRIPT_DIR/../daemon/analysis_daemon.dart"
[[ -f "$src" ]] || exit 0

# Compile into a per-SDK cache directory. The plugin root may not be writable, and the
# binary is invalid once the Dart version changes, so the version is part of the path.
cache="${XDG_CACHE_HOME:-$HOME/.cache}/vgv-ai-flutter-plugin/$version"
exe="$cache/analysis_daemon"
mkdir -p "$cache" 2>/dev/null || exit 0

if [[ ! -x "$exe" ]]; then
  # A mkdir lock serializes concurrent first-use compiles. The loser waits for the winner.
  lock="$cache/.compile.lock"
  if mkdir "$lock" 2>/dev/null; then
    trap 'rmdir "$lock" 2>/dev/null || true' EXIT
    dart compile exe "$src" -o "$exe" >/dev/null 2>&1 || true
    rmdir "$lock" 2>/dev/null || true
    trap - EXIT
  else
    for _ in $(seq 1 30); do
      [[ -x "$exe" ]] && break
      sleep 1
    done
  fi
fi

if [[ -x "$exe" ]]; then
  exec "$exe" "$root" "$registry"
fi

# Compilation failed or is still running elsewhere: run from source so this session still
# gets a warm daemon. Slower to start, but the startup cost is paid once.
exec dart run "$src" "$root" "$registry"
