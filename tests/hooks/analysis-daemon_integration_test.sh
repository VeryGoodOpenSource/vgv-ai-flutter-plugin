#!/bin/bash
# Integration test for the analysis daemon (plugin/hooks/daemon/analysis_daemon.dart).
#
# Usage: bash tests/hooks/analysis-daemon_integration_test.sh
#
# Unlike analyze_test.sh, which stubs the daemon, this runs the real daemon against a real
# Dart SDK on a throwaway package: it starts the daemon, waits for /health to report ready,
# then asserts that an injected type error comes back from /analyze quickly and that a clean
# file reports no fatal diagnostics. It proves the warm path actually works end to end.
#
# It needs a Dart SDK plus curl and jq. Where any is missing (for example the Script Tests
# CI job, which installs no Dart SDK), it prints a SKIP line and exits 0, so it never fails
# a build for a missing prerequisite. Run it locally, or wire a Dart setup step into CI, to
# exercise the daemon for real.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAEMON_SRC="$(cd "$SCRIPT_DIR/../../plugin/hooks/daemon" && pwd)/analysis_daemon.dart"
[ -f "$DAEMON_SRC" ] || { echo "daemon source not found: $DAEMON_SRC" >&2; exit 1; }

skip() { echo "SKIP: $1 (daemon integration test needs dart, curl and jq)"; exit 0; }
command -v dart >/dev/null 2>&1 || skip "dart not installed"
command -v curl >/dev/null 2>&1 || skip "curl not installed"
command -v jq >/dev/null 2>&1 || skip "jq not installed"

PASSED=0
FAILED=0
pass() { printf "  \033[32mPASS\033[0m  %s\n" "$1"; PASSED=$((PASSED + 1)); }
fail() { printf "  \033[31mFAIL\033[0m  %s\n        %s\n" "$1" "$2"; FAILED=$((FAILED + 1)); }

WORK_DIR="$(mktemp -d)"
DAEMON_PID=""
cleanup() {
  [ -n "$DAEMON_PID" ] && kill "$DAEMON_PID" 2>/dev/null || true
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

echo "=== analysis daemon integration test ==="

# A minimal, dependency-free Dart package so `dart pub get` resolves without network churn.
PKG="$WORK_DIR/pkg"
mkdir -p "$PKG/lib"
printf 'name: daemon_probe\nenvironment:\n  sdk: ^3.0.0\n' > "$PKG/pubspec.yaml"
printf 'int clean() => 1;\n' > "$PKG/lib/main.dart"
if ! (cd "$PKG" && dart pub get >/dev/null 2>&1); then
  skip "dart pub get failed (offline?)"
fi

REGISTRY="$WORK_DIR/registry.json"
# Run the daemon from source; compiling first would only add a one-time cost.
dart run "$DAEMON_SRC" "$PKG" "$REGISTRY" >/dev/null 2>&1 &
DAEMON_PID=$!

# Wait for the registry file, then for /health to report ready (initial analysis done).
PORT=""
TOKEN=""
for _ in $(seq 1 60); do
  if [ -z "$PORT" ] && [ -f "$REGISTRY" ]; then
    PORT=$(jq -r '.port // empty' "$REGISTRY" 2>/dev/null || true)
    TOKEN=$(jq -r '.token // empty' "$REGISTRY" 2>/dev/null || true)
  fi
  if [ -n "$PORT" ]; then
    ready=$(curl -s --max-time 3 -H "Authorization: Bearer $TOKEN" \
      "http://127.0.0.1:$PORT/health" 2>/dev/null | jq -r '.ready // false' 2>/dev/null || echo false)
    [ "$ready" = "true" ] && break
  fi
  sleep 1
done

if [ -z "$PORT" ] || [ "$ready" != "true" ]; then
  fail "daemon reaches ready" "no healthy daemon after warm-up (port='$PORT')"
  echo "=== Results: $PASSED passed, $FAILED failed ==="
  exit 1
fi
pass "daemon reaches ready"

analyze() {
  curl -s --max-time 25 -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
    -d "$(jq -cn --arg f "$1" '{file:$f}')" "http://127.0.0.1:$PORT/analyze"
}

# Clean file: no fatal diagnostics.
clean_resp=$(analyze "$PKG/lib/main.dart")
if [ "$(jq -r '.fatal' <<<"$clean_resp" 2>/dev/null)" = "false" ]; then
  pass "clean file reports no fatal diagnostics"
else
  fail "clean file reports no fatal diagnostics" "response: $clean_resp"
fi

# Inject a type error and time how long the warm server takes to report it.
printf 'int broken() {\n  final int x = %s;\n  return x;\n}\n' "'oops'" > "$PKG/lib/main.dart"
start=$(date +%s%N)
err_resp=$(analyze "$PKG/lib/main.dart")
elapsed_ms=$(( ( $(date +%s%N) - start ) / 1000000 ))
if [ "$(jq -r '.fatal' <<<"$err_resp" 2>/dev/null)" = "true" ]; then
  pass "injected type error is reported (${elapsed_ms}ms)"
else
  fail "injected type error is reported" "response: $err_resp"
fi
# Generous bound for CI; the warm path is milliseconds to ~1s even on large projects.
if [ "$elapsed_ms" -lt 5000 ]; then
  pass "warm diagnostics return under 5s (${elapsed_ms}ms)"
else
  fail "warm diagnostics return under 5s" "took ${elapsed_ms}ms"
fi

echo ""
echo "=== Results: $PASSED passed, $FAILED failed ==="
[ "$FAILED" -gt 0 ] && exit 1
exit 0
