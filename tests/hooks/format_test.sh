#!/bin/bash
# Tests for format.sh
#
# Usage: bash tests/hooks/format_test.sh
#
# The hook reads a JSON payload from stdin and runs `dart format` on the edited file. It
# always exits 0 (non-blocking), so these cases assert on which file dart was asked to
# format and on the skip notice, not on exit status alone. Every case runs against a
# stubbed dart on a PATH holding only that stub, jq and a few core tools, so results do
# not depend on the Dart SDK or on whether it is installed.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOKS_DIR="$(cd "$SCRIPT_DIR/../../plugin/hooks/scripts" && pwd)"
HOOK="$HOOKS_DIR/format.sh"
[ -f "$HOOK" ] || { echo "hook not found: $HOOK" >&2; exit 1; }

if ! command -v jq >/dev/null 2>&1; then
  echo "jq is required to run these tests" >&2
  exit 1
fi

PASSED=0
FAILED=0

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
# Resolve symlinks (macOS /var -> /private/var) so expected paths match what the hook sees.
WORK_DIR="$(cd "$WORK_DIR" && pwd -P)"

# The hook runs on a PATH built from symlinks to the few tools it needs, so a test
# machine's own dart can never stand in for the stub, and leaving dart out of that PATH
# really does make it missing.
mkdir -p "$WORK_DIR/sys-bin" "$WORK_DIR/jq-bin" "$WORK_DIR/dart-bin"
for tool in bash sh cat dirname; do
  ln -s "$(command -v "$tool")" "$WORK_DIR/sys-bin/$tool"
done
ln -s "$(command -v jq)" "$WORK_DIR/jq-bin/jq"
BASE_PATH="$WORK_DIR/sys-bin"
FULL_PATH="$WORK_DIR/dart-bin:$WORK_DIR/jq-bin:$BASE_PATH"

# Install a stubbed dart that records its arguments in dart-calls.
stub_dart() {
  printf '#!/bin/sh\necho "$@" >> "%s/dart-calls"\nexit 0\n' "$WORK_DIR" > "$WORK_DIR/dart-bin/dart"
  chmod +x "$WORK_DIR/dart-bin/dart"
}

payload_for() { jq -cn --arg p "$1" '{tool_name:"Edit",tool_input:{file_path:$p}}'; }

# Runs the hook and stores its exit status and stderr in STATUS and STDERR.
# Usage: run_hook <payload> [PATH]
# Set HOOK_FLUTTER_ROOT to run with FLUTTER_ROOT exported (where the hook looks for dart
# when PATH has none).
run_hook() {
  local payload="$1" path="${2:-$FULL_PATH}"
  rm -f "$WORK_DIR/dart-calls"
  STATUS=0
  (cd "$WORK_DIR" && printf '%s' "$payload" \
    | env -i PATH="$path" HOME="$WORK_DIR" FLUTTER_ROOT="${HOOK_FLUTTER_ROOT:-}" bash "$HOOK" 2>"$WORK_DIR/stderr" >/dev/null) || STATUS=$?
  STDERR=$(cat "$WORK_DIR/stderr")
}

dart_ran() { [ -e "$WORK_DIR/dart-calls" ]; }
dart_ran_on() { grep -qxF "format $1" "$WORK_DIR/dart-calls" 2>/dev/null; }

pass() { printf "  \033[32mPASS\033[0m  %s\n" "$1"; PASSED=$((PASSED + 1)); }
fail() { printf "  \033[31mFAIL\033[0m  %s\n        %s\n" "$1" "$2"; FAILED=$((FAILED + 1)); }

echo "=== format tests ==="

echo ""
echo "--- Not this hook's business (exit 0, dart not run) ---"
stub_dart
run_hook "$(payload_for "$WORK_DIR/notes.txt")"
if [ "$STATUS" = 0 ] && ! dart_ran; then pass "non-Dart file"; else fail "non-Dart file" "status $STATUS; dart_ran=$(dart_ran && echo yes || echo no)"; fi

run_hook '{"tool_name":"Edit","tool_input":{}}'
if [ "$STATUS" = 0 ] && ! dart_ran; then pass "no file_path"; else fail "no file_path" "status $STATUS"; fi

run_hook "$(payload_for "$WORK_DIR/a.dart")" "$WORK_DIR/dart-bin:$BASE_PATH"
if [ "$STATUS" = 0 ] && [[ "$STDERR" == *"jq not found"* ]] && ! dart_ran; then
  pass "jq missing skips"
else
  fail "jq missing skips" "status $STATUS; stderr: $STDERR"
fi

echo ""
echo "--- Dart file formatted (exit 0, dart run on the file) ---"
stub_dart
run_hook "$(payload_for "$WORK_DIR/a.dart")"
if [ "$STATUS" = 0 ] && dart_ran_on "$WORK_DIR/a.dart"; then
  pass "dart format ran on the file"
else
  fail "dart format ran on the file" "status $STATUS; calls: $(cat "$WORK_DIR/dart-calls" 2>/dev/null)"
fi

echo ""
echo "--- dart cannot be found (exit 0, skipped, dart not run) ---"
# No dart on PATH, no FLUTTER_ROOT, and (on a normal CI runner) no /opt/flutter: the hook
# prints why it skipped instead of silently swallowing the missing SDK.
stub_dart
run_hook "$(payload_for "$WORK_DIR/a.dart")" "$WORK_DIR/jq-bin:$BASE_PATH"
if [ "$STATUS" = 0 ] && [[ "$STDERR" == *"dart not found"* ]] && [[ "$STDERR" == *"skipping"* ]] && ! dart_ran; then
  pass "dart not found skips formatting"
else
  fail "dart not found skips formatting" "status $STATUS; dart_ran=$(dart_ran && echo yes || echo no); stderr: $STDERR"
fi

# dart is off PATH but reachable through FLUTTER_ROOT/bin: the hook finds it there and runs it.
mkdir -p "$WORK_DIR/flutter-sdk/bin"
printf '#!/bin/sh\necho "$@" >> "%s/dart-calls"\nexit 0\n' "$WORK_DIR" > "$WORK_DIR/flutter-sdk/bin/dart"
chmod +x "$WORK_DIR/flutter-sdk/bin/dart"
HOOK_FLUTTER_ROOT="$WORK_DIR/flutter-sdk"
run_hook "$(payload_for "$WORK_DIR/a.dart")" "$WORK_DIR/jq-bin:$BASE_PATH"
HOOK_FLUTTER_ROOT=""
if [ "$STATUS" = 0 ] && dart_ran_on "$WORK_DIR/a.dart"; then
  pass "dart found through FLUTTER_ROOT"
else
  fail "dart found through FLUTTER_ROOT" "status $STATUS; calls: $(cat "$WORK_DIR/dart-calls" 2>/dev/null); stderr: $STDERR"
fi

echo ""
echo "=== Results: $PASSED passed, $FAILED failed ==="

if [ "$FAILED" -gt 0 ]; then
  exit 1
fi
