#!/bin/bash
# Shared helpers for the persistent Dart analysis daemon. Sourced by analyze.sh and
# warm-analysis-daemon.sh, never executed directly.
#
# Every function is best-effort: it returns non-zero rather than aborting the caller, so
# the analyze hook can always fall back to a cold `dart analyze`. A broken or missing
# daemon must never make the hook worse than the status quo.

# Directory holding one registry JSON per project root. Each file is named for a hash of
# the root and records {pid, port, token, root, dartVersion, startedAt}. It mirrors the
# cache layout the daemon binary is compiled into.
daemon_registry_dir() {
  echo "${XDG_CACHE_HOME:-$HOME/.cache}/vgv-ai-flutter-plugin/daemons"
}

# Print a stable hash of $1 (a project root), used as the registry file name. Prefers
# sha1sum, then shasum; with neither, a reversible slug keeps the feature working.
daemon_root_hash() {
  local root="$1"
  if command -v sha1sum >/dev/null 2>&1; then
    printf '%s' "$root" | sha1sum | cut -d' ' -f1
  elif command -v shasum >/dev/null 2>&1; then
    printf '%s' "$root" | shasum -a 1 | cut -d' ' -f1
  else
    printf '%s' "$root" | tr -c 'A-Za-z0-9' '_'
  fi
}

# Print the absolute registry file path for a project root.
daemon_registry_file() {
  printf '%s/%s.json' "$(daemon_registry_dir)" "$(daemon_root_hash "$1")"
}

# Print the project root for the file $1: the nearest ancestor directory with a
# pubspec.yaml, promoted to the outermost ancestor that declares a pub `workspace:` when
# the file's package opts into one (`resolution: workspace`). A monorepo then gets one
# daemon rather than one per package, which the pub workspaces docs recommend for memory.
# Fails when no pubspec.yaml exists above the file (scratch files, generated code).
resolve_project_root() {
  local dir pkg root
  dir=$(CDPATH='' cd -- "$(dirname -- "$1")" 2>/dev/null && pwd) || return 1
  while [[ ! -f "$dir/pubspec.yaml" ]]; do
    [[ "$dir" == "/" ]] && return 1
    dir=$(dirname -- "$dir")
  done
  pkg="$dir"
  root="$pkg"
  if grep -Eq '^resolution:[[:space:]]*["'\'']?workspace' "$pkg/pubspec.yaml"; then
    while [[ "$dir" != "/" ]]; do
      dir=$(dirname -- "$dir")
      if [[ -f "$dir/pubspec.yaml" ]] && grep -Eq '^workspace:' "$dir/pubspec.yaml"; then
        root="$dir"
      fi
    done
  fi
  printf '%s' "$root"
}

# True when the daemon described by the registry file $1 answers /health as ready. When
# the local Dart version can be read and differs from the daemon's stamp, the daemon is
# treated as stale (not ready), so the hook respawns one built against the current SDK.
daemon_healthy() {
  local reg="$1" port token resp ready local_ver daemon_ver
  port=$(jq -r '.port // empty' "$reg" 2>/dev/null) || return 1
  token=$(jq -r '.token // empty' "$reg" 2>/dev/null) || return 1
  [[ -n "$port" && -n "$token" ]] || return 1
  resp=$(curl -s -S --max-time 3 -H "Authorization: Bearer $token" \
    "http://127.0.0.1:$port/health" 2>/dev/null) || return 1
  ready=$(jq -r 'if .ready == true then "1" else "0" end' <<<"$resp" 2>/dev/null) || return 1
  [[ "$ready" == "1" ]] || return 1
  if command -v dart >/dev/null 2>&1; then
    local_ver=$(dart --version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
    daemon_ver=$(jq -r '.dartVersion // empty' <<<"$resp" 2>/dev/null)
    if [[ -n "$local_ver" && -n "$daemon_ver" && "$local_ver" != "$daemon_ver" ]]; then
      return 1
    fi
  fi
  return 0
}

# Ask the daemon in registry file $1 to analyze file $2. Prints the analyzer-style text to
# stdout and returns 0 when the file is clean, 2 when it has errors or warnings (same
# severities that make `dart analyze` fail), and 1 when the daemon could not be used, so
# the caller falls back. The response must be well-formed JSON from our daemon or this
# returns 1.
daemon_analyze() {
  local reg="$1" file="$2" port token body resp fatal text
  port=$(jq -r '.port // empty' "$reg" 2>/dev/null) || return 1
  token=$(jq -r '.token // empty' "$reg" 2>/dev/null) || return 1
  [[ -n "$port" && -n "$token" ]] || return 1
  body=$(jq -cn --arg f "$file" '{file:$f}') || return 1
  resp=$(curl -s -S --max-time "${VGV_ANALYZE_DAEMON_TIMEOUT:-25}" \
    -H "Authorization: Bearer $token" -H "Content-Type: application/json" \
    -d "$body" "http://127.0.0.1:$port/analyze" 2>/dev/null) || return 1
  [[ -n "$resp" ]] || return 1
  fatal=$(jq -r 'if .fatal == true then "1" else "0" end' <<<"$resp" 2>/dev/null) || return 1
  text=$(jq -r '.text // ""' <<<"$resp" 2>/dev/null) || return 1
  printf '%s' "$text"
  [[ "$fatal" == "1" ]] && return 2
  return 0
}

# Start a daemon for project root $1 in the background, detached from the hook, and return
# immediately. Best-effort: does nothing when dart is absent, when the launcher is missing,
# or when disabled. The launcher compiles the daemon on first use and runs it.
daemon_spawn() {
  local root="$1"
  [[ "${VGV_ANALYZE_DAEMON:-1}" == "0" ]] && return 0
  command -v dart >/dev/null 2>&1 || return 0
  local launcher="${VGV_ANALYZE_DAEMON_LAUNCHER:-$DAEMON_COMMON_DIR/analysis-daemon.sh}"
  [[ -f "$launcher" ]] || return 0
  local reg
  reg=$(daemon_registry_file "$root")
  if command -v setsid >/dev/null 2>&1; then
    setsid bash "$launcher" "$root" "$reg" >/dev/null 2>&1 </dev/null &
  else
    nohup bash "$launcher" "$root" "$reg" >/dev/null 2>&1 </dev/null &
  fi
  disown 2>/dev/null || true
  return 0
}

# Directory this file lives in, so daemon_spawn can find the launcher beside it.
DAEMON_COMMON_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
