#!/bin/bash
# Tests for block-cli-workarounds.sh
#
# Usage: bash tests/hooks/block-cli-workarounds_test.sh
#
# The hook reads a JSON payload from stdin. It exits 0 with a deny decision on stdout
# when the command is blocked, or exits 0 with no output when it stands aside. Every
# case reads the decision value itself, never just the presence of a decision, and
# treats a non-zero exit as its own outcome so a crashing hook cannot pass as
# "stood aside". Every case runs against a stubbed very_good on a PATH that contains
# nothing else, so results do not depend on what is installed on the machine.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOKS_DIR="$(cd "$SCRIPT_DIR/../../plugin/hooks/scripts" && pwd)"
HOOK="$HOOKS_DIR/block-cli-workarounds.sh"
[ -f "$HOOK" ] || { echo "hook not found: $HOOK" >&2; exit 1; }

PASSED=0
FAILED=0

STUB_DIR="$(mktemp -d)"
trap 'rm -rf "$STUB_DIR"' EXIT

# The hook reads a marker the very-good-cli MCP server's launcher writes to tell whether
# that server is running. Point the hook at a marker directory under the sandbox and drive
# it from the tests. With a marker present the hook denies as before; with none it lets the
# command through. mark_server_running writes this script's own PID, which stays alive, so
# the hook's liveness check (kill -0) sees a running server.
MARKER_DIR="$STUB_DIR/mcp-markers"
mark_server_running() { mkdir -p "$MARKER_DIR"; printf '%s\n' "$$" > "$MARKER_DIR/very-good-cli.running"; }
mark_server_stopped() { rm -f "$MARKER_DIR/very-good-cli.running"; }

# jq reaches the hook through a directory holding nothing but jq. Putting jq's own
# directory on PATH drags its neighbours in with it, and on a Homebrew machine those
# include dart, which no_dart then cannot make disappear.
mkdir -p "$STUB_DIR/jq-bin"
ln -s "$(command -v jq)" "$STUB_DIR/jq-bin/jq"
BASE_PATH="$STUB_DIR/jq-bin:/usr/bin:/bin:/usr/sbin:/sbin"

# The dart_missing cases need a PATH on which dart does not resolve. Say so outright
# rather than quietly exercise the other branch.
if PATH="$BASE_PATH" command -v dart >/dev/null 2>&1; then
  echo "BASE_PATH resolves dart; the dart_missing cases cannot run here" >&2
  exit 1
fi

# Install a stubbed very_good. With a version argument the stub reports that version;
# with no argument it fails the way the real shim does when `dart` is missing from PATH.
# Usage: stub_cli [version]
stub_cli() {
  local version="${1:-}"
  local target="$STUB_DIR/very_good"
  if [ -z "$version" ]; then
    printf '#!/bin/sh\necho "very_good: dart: command not found" >&2\nexit 127\n' > "$target"
  else
    printf '#!/bin/sh\necho "%s"\n' "$version" > "$target"
  fi
  chmod +x "$target"
}

no_cli() { rm -f "$STUB_DIR/very_good"; }

# Install or remove a stubbed dart. The hooks only probe for its presence, so the stub
# needs no behavior: it is what separates "dart is off this PATH" from "dart runs and
# the version is still unreadable", which carry different diagnoses.
stub_dart() { printf '#!/bin/sh\nexit 0\n' > "$STUB_DIR/dart"; chmod +x "$STUB_DIR/dart"; }
no_dart() { rm -f "$STUB_DIR/dart"; }

# Run the hook on a payload. Sets LAST_RESULT to the permissionDecision ("deny"/"allow"),
# "aside" when the hook exited 0 with no decision, or "exit:<status>" on a non-zero exit.
# The full stdout is left in LAST_OUTPUT for reason assertions. These are globals rather
# than printed values so that assertions do not have to call this in a subshell.
LAST_OUTPUT=""
LAST_RESULT=""
run_hook_payload() {
  local payload="$1"
  local status=0
  LAST_OUTPUT=$(printf '%s' "$payload" \
    | env -i PATH="$STUB_DIR:$BASE_PATH" HOME="$STUB_DIR" PUB_CACHE="$STUB_DIR/pub-cache" \
        VGV_MCP_MARKER_DIR="$MARKER_DIR" \
        bash "$HOOK" 2>/dev/null) || status=$?
  if [ "$status" -ne 0 ]; then
    LAST_RESULT="exit:$status"
  elif [ -z "$LAST_OUTPUT" ]; then
    LAST_RESULT="aside"
  else
    local decision context
    decision=$(echo "$LAST_OUTPUT" | jq -r '.hookSpecificOutput.permissionDecision // empty')
    context=$(echo "$LAST_OUTPUT" | jq -r '.hookSpecificOutput.additionalContext // empty')
    if [ -n "$decision" ]; then
      LAST_RESULT="$decision"
    elif [ -n "$context" ]; then
      LAST_RESULT="allow-note"
    else
      LAST_RESULT="malformed"
    fi
  fi
}

# Run hook with a command as the shell tool (no tool_name, the way Claude Code's
# hooks.json matcher delivers it).
run_hook() {
  run_hook_payload "$(jq -n --arg c "$1" '{"tool_input":{"command":$c}}')"
}

# Show newlines as ~ so multi-line commands keep the columns aligned.
label_of() { printf '%s' "$1" | tr '\n' '~'; }

assert_blocked() {
  local cmd="$1"
  run_hook "$cmd"
  if [ "$LAST_RESULT" = "deny" ]; then
    printf "  \033[32mPASS\033[0m  blocked:  %s\n" "$(label_of "$cmd")"
    PASSED=$((PASSED + 1))
  else
    printf "  \033[31mFAIL\033[0m  expected deny but got %s:  %s\n" "$LAST_RESULT" "$(label_of "$cmd")"
    FAILED=$((FAILED + 1))
  fi
}

assert_allowed() {
  local cmd="$1"
  run_hook "$cmd"
  if [ "$LAST_RESULT" = "aside" ]; then
    printf "  \033[32mPASS\033[0m  allowed:  %s\n" "$(label_of "$cmd")"
    PASSED=$((PASSED + 1))
  else
    printf "  \033[31mFAIL\033[0m  expected aside but got %s:  %s\n" "$LAST_RESULT" "$(label_of "$cmd")"
    FAILED=$((FAILED + 1))
  fi
}

# A blocked pair is let through with an informational note when the MCP server is not
# running. The hook adds no permissionDecision, so the host's own permission rules decide.
assert_allowed_with_note() {
  local cmd="$1"
  run_hook "$cmd"
  if [ "$LAST_RESULT" = "allow-note" ]; then
    printf "  \033[32mPASS\033[0m  allowed+note:  %s\n" "$(label_of "$cmd")"
    PASSED=$((PASSED + 1))
  else
    printf "  \033[31mFAIL\033[0m  expected allow-note but got %s:  %s\n" "$LAST_RESULT" "$(label_of "$cmd")"
    FAILED=$((FAILED + 1))
  fi
}

# Assert that the last hook output's additionalContext contains a string.
assert_note_contains() {
  local needle="$1" label="$2"
  local context
  context=$(echo "$LAST_OUTPUT" | jq -r '.hookSpecificOutput.additionalContext // ""')
  if [[ "$context" == *"$needle"* ]]; then
    printf "  \033[32mPASS\033[0m  note mentions %-12s %s\n" "'$needle':" "$label"
    PASSED=$((PASSED + 1))
  else
    printf "  \033[31mFAIL\033[0m  note lacks '%s':  %s\n    got: %s\n" "$needle" "$label" "$context"
    FAILED=$((FAILED + 1))
  fi
}

# Assert that the last hook output's permissionDecisionReason contains a string.
assert_reason_contains() {
  local needle="$1" label="$2"
  local reason
  reason=$(echo "$LAST_OUTPUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // ""')
  if [[ "$reason" == *"$needle"* ]]; then
    printf "  \033[32mPASS\033[0m  reason mentions %-12s %s\n" "'$needle':" "$label"
    PASSED=$((PASSED + 1))
  else
    printf "  \033[31mFAIL\033[0m  reason lacks '%s':  %s\n    got: %s\n" "$needle" "$label" "$reason"
    FAILED=$((FAILED + 1))
  fi
}

# Edit with Write/Edit, not a heredoc: the hook reads the heredoc body and denies it.

echo "=== block-cli-workarounds tests ==="
stub_cli 1.6.0
# Default to a running very-good-cli MCP server, so a matched pair is denied as before.
# The "MCP server running gate" section at the end drives the server-stopped behavior.
mark_server_running
echo ""
echo "--- Should be BLOCKED ---"
assert_blocked "dart test"
assert_blocked "flutter test"
assert_blocked "dart test test/routing/foo_test.dart"
assert_blocked "flutter test --coverage"
assert_blocked "dart create my_app"
assert_blocked "flutter create my_app"
assert_blocked "very_good create flutter_app --project-name my_app"
assert_blocked "very_good test --coverage --min-coverage 100"
# `very_good dart` runs the Dart test suite: `very_good --help` describes it, and the
# `very_good test` entry points at it. Issue #147 lists it as allowed, which is an error
# in that table -- allowing it is a bypass, and the old script had one here.
assert_blocked "very_good dart test --coverage"
assert_blocked "very_good packages check licenses"
assert_blocked "cd /path && dart test"
assert_blocked "ENV=1 && flutter test --coverage"
# `dart run test` runs package:test exactly like `dart test` (issue #179).
assert_blocked "dart run test"
assert_blocked "dart run test/foo_test.dart"

echo ""
echo "--- Should be ALLOWED ---"
assert_allowed "dart analyze lib/foo.dart"
assert_allowed "dart format lib/foo.dart"
assert_allowed "dart pub get"
assert_allowed "dart fix --apply"
assert_allowed "flutter pub get"
assert_allowed "flutter analyze"
assert_allowed "dart run build_runner build"
# The three repro commands from issue #60: a .dart path followed by a test/ path.
assert_allowed "git add lib/router.dart test/router_test.dart"
assert_allowed "dart analyze lib/foo.dart test/bar_test.dart"
assert_allowed "git commit -- lib/foo.dart test/bar.dart"
assert_allowed "git commit -m 'fix dart test hook'"
assert_allowed "echo 'flutter create is blocked'"
assert_allowed "gh pr create --body 'use dart test instead'"
assert_allowed "git log --grep='dart test'"
assert_allowed "ls"
assert_allowed "pwd"
assert_allowed ""
assert_allowed "   "

echo ""
echo "--- Quoted text is data (issue #147) ---"

# A quoted `|` is not a pipe. Both positions, since the bug only fired mid-alternation.
assert_allowed "grep -nE \"very_good|flutter test|foo\" CLAUDE.md"
assert_allowed "grep -nE \"very_good|flutter test\" CLAUDE.md"
assert_allowed "grep -nE \"flutter test|very_good|foo\" AGENTS.md"
assert_allowed "rg 'flutter create|dart create' docs/"

# A quoted phrase is a single word and runs nothing.
assert_allowed "echo \"flutter test\""
assert_allowed "echo 'flutter test'"
assert_allowed "git commit -m \"ban flutter test | dart test\""

# One quote type is inert inside the other.
assert_allowed "echo 'say \"flutter test\" now'"
assert_allowed "echo \"say 'flutter test' now\""

# Escapes and unbalanced quotes.
assert_allowed "echo \\\"flutter test\\\""
assert_allowed "grep \"flutter test file.md"
assert_blocked "flutter test --name \"my app\""

# A quoted string may span newlines and is still one word.
assert_allowed "$(printf 'echo "hello\nflutter test\nworld"')"

echo ""
echo "--- Command position ---"

# Unquoted separators open a command position.
assert_blocked "echo hi; flutter test"
assert_blocked "echo hi | flutter test"
assert_blocked "echo hi & flutter test"
assert_blocked "test -d lib || flutter test"

# A prefix is still an invocation.
assert_blocked "ENV=1 flutter test"
assert_blocked "CI=true COVERAGE=1 dart test"
assert_blocked "(flutter test)"
assert_blocked "\$(flutter test)"
assert_blocked "\`flutter test\`"
assert_blocked "echo start && (very_good test)"

# Wrappers need no list: every adjacent word pair is checked.
assert_blocked "fvm flutter test"
assert_blocked "command flutter test"
assert_blocked "env flutter test"
assert_blocked "env FOO=1 flutter test"
assert_blocked "env -i flutter test"
assert_blocked "sudo flutter test"
assert_blocked "sudo -u ci flutter test"
assert_blocked "nohup flutter test"
assert_blocked "exec flutter test"
assert_blocked "time flutter test"
assert_blocked "timeout 60 flutter test"
assert_blocked "nice -n 10 flutter test"
assert_blocked "xargs flutter test"

# melos runs commands across a VGV monorepo.
assert_blocked "melos exec -- flutter test"
assert_blocked "melos exec --concurrency 1 -- dart test"

# Shell keywords and brace groups are separators.
assert_blocked "if true; then flutter test; fi"
assert_blocked "for f in a; do flutter test; done"
assert_blocked "{ flutter test; }"
assert_blocked "while :; do dart test; done"

# Match on the basename.
assert_blocked "/usr/local/bin/flutter test"
assert_blocked "./flutter test"
assert_blocked "\$FLUTTER_ROOT/bin/flutter test"
assert_blocked "../sdk/bin/dart test"

# ...but only when the wrapped command is itself blocked.
assert_allowed "fvm flutter pub get"
assert_allowed "command -v flutter"
assert_allowed "env | grep PATH"
assert_allowed "melos exec -- dart analyze"
assert_allowed "timeout 60 dart pub get"
assert_allowed "/usr/local/bin/flutter analyze"

# A wrapper with nothing after it has no pair to match.
assert_allowed "fvm"
assert_allowed "env -i"
assert_allowed "ENV=1"

# A basename that only resembles the command.
assert_allowed "git add lib/router.dart test/router_test.dart"
assert_allowed "cp foo.dart test/"
assert_allowed "ls bin/flutter_tools"

# Comments are not modelled. `; dart test` inside one is denied: accepted, since the
# agent does not write comments in tool calls.
assert_blocked "$(printf '# a comment\nflutter test')"
assert_blocked "$(printf 'ls # note\ncd pkg\nflutter test')"
assert_allowed "$(printf '# it%ss broken\nls -la' "'")"
assert_blocked "ls # fix; dart test"

# `$( )` and backticks run inside double quotes. Single quotes and `\$` are inert.
assert_blocked "OUT=\"\$(flutter test)\""
assert_blocked "echo \"\$(flutter test)\""
assert_blocked "echo \"\`flutter test\`\""
assert_blocked "if [ -z \"\$(dart test)\" ]; then echo x; fi"
assert_allowed "echo \"\\\$(flutter test)\""
assert_allowed "echo '\$(flutter test)'"
assert_allowed "echo \"\$(date) building\""
assert_allowed "VAR=\"\$(ls)\"; dart analyze"

# Quoted spans are consumed left to right, so an apostrophe inside "..." cannot open
# a span of its own and hide what follows it.
assert_blocked "echo \"don't\" && flutter test && echo 'x'"
assert_blocked "git commit -m \"it's\" && flutter test && git commit -m \"don't\""
assert_blocked "echo \"it's fine\"; dart test"
assert_allowed "echo \"don't\" && ls && echo 'x'"

# eval and sh -c run their string.
assert_blocked "eval \"flutter test\""
assert_blocked "bash -c 'flutter test'"
assert_blocked "sh -c \"flutter test\""
assert_blocked "zsh -c \"cd pkg && dart test\""

echo ""
echo "--- Documented non-goals ---"
#
# Denied on purpose and pinned. The pair is matched anywhere in the call, so a command
# taking flutter or dart as an argument is refused too. Narrowing the match to a command
# position would need a list of wrappers, and fvm and melos are exactly what has to stay
# caught, so this is the cheaper side of the trade.
assert_blocked "echo flutter test"
assert_blocked "man flutter test"
assert_blocked "which flutter test"

# Allowed on purpose and pinned. A variable needs execution to resolve; the rest are
# forms nobody types.
assert_allowed "F=flutter; \$F test"
assert_allowed "\"flutter\" test"
assert_allowed "'dart' test"
assert_allowed "$(printf 'flutter \\\ntest --coverage')"

# A quoted delimiter stops the shell expanding the body, so it is data even inside
# "$( )", the usual way a commit message or PR body is passed.
assert_allowed $'git commit -m "$(cat <<\'EOF\'\nfix: stop running flutter test by hand\nEOF\n)"'
assert_allowed $'gh pr create --body "$(cat <<\'EOF\'\nThis PR makes flutter test unnecessary.\nEOF\n)"'

# A quoted delimiter stops expansion, not execution. When the body is fed to a shell it
# is a script, so it stays in place and is scanned.
assert_blocked $'bash <<\'EOF\'\nflutter test\nEOF'
assert_blocked $'cat <<\'EOF\' | sh\nflutter test\nEOF'
assert_blocked $'sh <<\'X\'\nflutter test\nX'
assert_blocked $'bash <<-\'EOF\'\n\tflutter test\n\tEOF'
assert_blocked $'/bin/bash <<\'EOF\'\nflutter test\nEOF'

# ...but only a shell runs the body. `push` is not `sh`.
assert_allowed $'git push <<\'EOF\'\nflutter test\nEOF'

# An unquoted delimiter does expand $( ), so its body is still scanned and denied.
assert_blocked "$(printf 'cat <<EOF\nflutter test\nEOF')"

echo ""
echo "--- Tool scoping ---"

# Run hook with an explicit tool_name alongside the command.
run_hook_for_tool() {
  run_hook_payload "$(jq -n --arg t "$1" --arg c "$2" '{"tool_name":$t,"tool_input":{"command":$c}}')"
}

# Usage: assert_tool_result deny|aside <tool_name> <command>
assert_tool_result() {
  local expected="$1"
  local tool="$2"
  local cmd="$3"
  run_hook_for_tool "$tool" "$cmd"
  if [ "$LAST_RESULT" = "$expected" ]; then
    printf "  \033[32mPASS\033[0m  %-8s %-22s %s\n" "$expected" "$tool" "$cmd"
    PASSED=$((PASSED + 1))
  else
    printf "  \033[31mFAIL\033[0m  expected %s but got %s:  %s / %s\n" "$expected" "$LAST_RESULT" "$tool" "$cmd"
    FAILED=$((FAILED + 1))
  fi
}

# The host's shell tool is this hook's business, whatever it is named.
assert_tool_result deny  "Bash"  "flutter test"
assert_tool_result deny  "Shell" "flutter test"
assert_tool_result deny  "Bash"  "very_good create flutter_app"

# Anything else is not. An unrelated MCP tool can carry a `command` argument of its own,
# and reaches this hook on any host that does not apply the hooks.json matcher.
assert_tool_result aside "MCP:run_terminal_cmd" "flutter test"
assert_tool_result aside "MCP:browser_tabs"     "flutter test"
assert_tool_result aside "mcp__some-server__exec" "dart test --coverage"
assert_tool_result aside "Write"                "flutter test"

echo ""
echo "--- Deny reason follows the CLI status ---"

stub_cli 1.6.0
assert_blocked "flutter test"
assert_reason_contains "MCP 'test' tool" "current CLI redirects to the MCP tool"

# The reason names the match.
assert_reason_contains "Matched: flutter test" "deny reason quotes the matched command"
assert_reason_contains "an argument that reads like one is refused too" \
  "deny reason says an argument can trigger the match"

assert_blocked "fvm dart create my_app"
assert_reason_contains "Matched: dart create" "wrapper is skipped in the matched command"

# very_good hits name the match too.
assert_blocked "very_good packages check licenses"
assert_reason_contains "Matched: very_good packages" "very_good hits name the matched command"

assert_blocked "very_good dart test --coverage"
assert_reason_contains "'very_good dart test' via shell" \
  "very_good dart is named as itself, not as the dart test inside it"

stub_cli 1.2.9
assert_blocked "flutter test"
assert_reason_contains "too old" "outdated CLI asks for an update"

no_cli
assert_blocked "flutter test"
assert_reason_contains "not found" "missing CLI asks for an install"

# The MCP server starts through the same very_good shim, so redirecting to it when the
# shim cannot exec dart would be a dead end. The reason must point at PATH instead.
stub_cli
assert_blocked "flutter test"
assert_reason_contains "dart is not on the PATH" "CLI that cannot run points at PATH, not the MCP tool"

# With dart on PATH the shim runs, so the MCP server is not a dead end and the reason
# must still redirect to it rather than blame PATH.
stub_dart
stub_cli
assert_blocked "flutter test"
assert_reason_contains "MCP 'test' tool" "unreadable version with dart present still redirects"
assert_reason_contains "very_good --version" "unreadable version with dart present asks for a rebuild"
no_dart

echo ""
echo "--- Deny reason says the whole call was refused ---"

# A command chained with the blocked one is refused with it. Every reason must say so,
# or the agent assumes the chained command's side effect happened.
stub_cli 1.6.0
assert_blocked "python3 edit_pubspec.py && dart test"
assert_reason_contains "none of it ran" "chained command, current CLI"

stub_cli 1.2.9
assert_blocked "python3 edit_pubspec.py && dart test"
assert_reason_contains "none of it ran" "chained command, outdated CLI"

no_cli
assert_blocked "python3 edit_pubspec.py && dart test"
assert_reason_contains "none of it ran" "chained command, missing CLI"

stub_cli
assert_blocked "python3 edit_pubspec.py && dart test"
assert_reason_contains "none of it ran" "chained command, CLI that cannot run"

echo ""
echo "--- MCP server running gate ---"
#
# The hook redirects to the very_good_cli MCP tool only when that server is running. In a
# session where the SDK arrived after startup (a Claude cloud session), the server never
# launched, so the command has to run directly rather than be sent to a tool that is absent.

# Server marked running: a matched pair is denied, as everywhere above.
stub_cli 1.6.0
mark_server_running
assert_blocked "flutter test"
assert_blocked "very_good test --coverage"

# No marker: the same pair is let through with a note, not denied.
mark_server_stopped
assert_allowed_with_note "flutter test"
assert_allowed_with_note "dart test"
assert_allowed_with_note "very_good create flutter_app --project-name my_app"
assert_allowed_with_note "dart run test"
assert_note_contains "MCP server is not running" "note explains why the command ran directly"

# A command that was never a workaround still just stands aside, server or not.
assert_allowed "dart analyze lib/foo.dart"

# No dart on PATH and no marker: still allowed. The server-not-running path supersedes the
# old dart_missing denial, so a cloud session where dart landed late can run tests directly.
no_dart
no_cli
assert_allowed_with_note "flutter test"
stub_cli
assert_allowed_with_note "dart test"

# A stale marker from a dead session names a PID that no longer resolves, so it never keeps
# a command blocked.
stub_cli 1.6.0
mkdir -p "$MARKER_DIR"
# PID 2^31 is far above any live process, so kill -0 fails and the marker reads as stale.
printf '%s\n' "2147483647" > "$MARKER_DIR/very-good-cli.running"
assert_allowed_with_note "flutter test"
mark_server_stopped
no_dart

echo ""
echo "=== Results: $PASSED passed, $FAILED failed ==="

if [ "$FAILED" -gt 0 ]; then
  exit 1
fi
