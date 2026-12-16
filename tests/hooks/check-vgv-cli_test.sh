#!/bin/bash
# Tests for check-vgv-cli.sh
#
# Usage: bash tests/hooks/check-vgv-cli_test.sh
#
# The hook reads a JSON payload from stdin and either emits a deny decision on stdout or
# exits silently, meaning it stood aside. It never approves a call: the plugin directory
# refuses a PreToolUse hook that can. A non-zero exit is its own
# outcome, never mistaken for standing aside. Every case runs against a
# stubbed very_good on a PATH that contains nothing else, so results do not depend on
# what is installed on the machine running the tests.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOKS_DIR="$(cd "$SCRIPT_DIR/../../plugin/hooks/scripts" && pwd)"
HOOK="$HOOKS_DIR/check-vgv-cli.sh"
[ -f "$HOOK" ] || { echo "hook not found: $HOOK" >&2; exit 1; }

PASSED=0
FAILED=0

STUB_DIR="$(mktemp -d)"
trap 'rm -rf "$STUB_DIR"' EXIT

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
# Usage: stub_cli [version] [--in-pub-cache]
stub_cli() {
  local version="${1:-}"
  local location="${2:-}"
  local target="$STUB_DIR/very_good"
  rm -rf "$STUB_DIR/pub-cache" "$STUB_DIR/very_good"
  if [ "$location" = "--in-pub-cache" ]; then
    mkdir -p "$STUB_DIR/pub-cache/bin"
    target="$STUB_DIR/pub-cache/bin/very_good"
  fi
  if [ -z "$version" ]; then
    printf '#!/bin/sh\necho "very_good: dart: command not found" >&2\nexit 127\n' > "$target"
  else
    printf '#!/bin/sh\necho "%s"\n' "$version" > "$target"
  fi
  chmod +x "$target"
}

no_cli() { rm -rf "$STUB_DIR/pub-cache" "$STUB_DIR/very_good"; }

# Prints the permissionDecision (only ever "deny"), "aside" when the hook exited 0 with
# no decision, or "exit:<status>" on a non-zero exit, so a crashing hook cannot pass
# as having stood aside.
run_hook() {
  local payload="$1"
  local output status=0
  output=$(printf '%s' "$payload" \
    | env -i PATH="$STUB_DIR:$BASE_PATH" HOME="$STUB_DIR" PUB_CACHE="$STUB_DIR/pub-cache" \
        bash "$HOOK" 2>/dev/null) || status=$?
  if [ "$status" -ne 0 ]; then
    echo "exit:$status"
  elif [ -z "$output" ]; then
    echo "aside"
  else
    echo "$output" | jq -r '.hookSpecificOutput.permissionDecision // "malformed"'
  fi
}

assert_decision() {
  local expected="$1" label="$2" payload="$3"
  local result
  result=$(run_hook "$payload")
  if [ "$result" = "$expected" ]; then
    printf "  \033[32mPASS\033[0m  %-10s %s\n" "$expected" "$label"
    PASSED=$((PASSED + 1))
  else
    printf "  \033[31mFAIL\033[0m  expected %s but got %s:  %s\n" "$expected" "$result" "$label"
    FAILED=$((FAILED + 1))
  fi
}

VGV_TOOL='{"tool_name":"mcp__very-good-cli__create","tool_input":{}}'
VGV_PLUGIN_TOOL='{"tool_name":"mcp__plugin_vgv-ai-flutter-plugin_very-good-cli__test","tool_input":{}}'
# A Very Good CLI tool reached through a claude.ai connector, i.e. running on the machine
# behind the connector rather than in this container. Claude Code names connector tools
# mcp__claude_ai_<server>__<tool>.
VGV_CONNECTOR_TOOL='{"tool_name":"mcp__claude_ai_very-good-cli__create","tool_input":{}}'
# The name a live PreToolUse hook received in a Claude cloud session linked to the user's
# computer, where the server runs.
VGV_REMOTE_TOOL='{"tool_name":"mcp__remote-devices__very-good-cli__create","tool_input":{}}'

echo "=== check-vgv-cli tests ==="
echo ""
echo "--- Tools that are not this hook's business (stand aside) ---"
no_cli
assert_decision aside "browser MCP call, Cursor naming"   '{"tool_name":"MCP:browser_tabs","tool_input":{"action":"list"}}'
assert_decision aside "browser MCP call, Claude naming"   '{"tool_name":"mcp__cursor-ide-browser__browser_navigate","tool_input":{}}'
assert_decision aside "shell tool call"                   '{"tool_name":"Bash","tool_input":{"command":"ls"}}'
assert_decision aside "empty payload"                     '{}'
assert_decision aside "null tool_name"                    '{"tool_name":null}'
# Cursor's preToolUse payload carries no server segment, so a genuine Very Good CLI call
# is indistinguishable from any other server's `test`. Standing aside is the safe result.
assert_decision aside "server-less MCP name"              '{"tool_name":"MCP:test","tool_input":{}}'

echo ""
echo "--- Very Good CLI tools, CLI present and current (stand aside, never approve) ---"
stub_cli 1.7.0
assert_decision aside "version above minimum"             "$VGV_TOOL"
assert_decision aside "marketplace-namespaced tool"       "$VGV_PLUGIN_TOOL"
stub_cli 1.6.0
assert_decision aside "version exactly at minimum"        "$VGV_TOOL"

echo ""
echo "--- Very Good CLI tools, CLI missing or outdated ---"
stub_cli 1.5.0
assert_decision deny  "version below minimum"             "$VGV_TOOL"
stub_cli 1.5.9
assert_decision deny  "patch release below minimum"       "$VGV_TOOL"
stub_cli 0.9.0
assert_decision deny  "major version below minimum"       "$VGV_TOOL"
no_cli
assert_decision deny  "CLI not installed"                 "$VGV_TOOL"

echo ""
echo "--- Very Good CLI tool running on another machine (stand aside) ---"
# The tool runs on the machine behind the claude.ai connector or on the user's linked
# computer, so this container's CLI is the wrong machine to judge. The hook must stand aside
# even where a local server with the same version state would be denied.
no_cli
assert_decision aside "connector tool, CLI absent here"   "$VGV_CONNECTOR_TOOL"
assert_decision aside "linked computer, CLI absent here"  "$VGV_REMOTE_TOOL"
stub_cli 1.5.0
assert_decision aside "connector tool, local CLI outdated" "$VGV_CONNECTOR_TOOL"

echo ""
echo "--- CLI reachable only through the pub-cache fallback ---"
stub_cli 1.6.0 --in-pub-cache
assert_decision aside "resolved from PUB_CACHE, not PATH" "$VGV_TOOL"

echo ""
echo "--- Version unreadable (shim present, dart missing) ---"
stub_cli
assert_decision aside "inconclusive check does not deny"  "$VGV_TOOL"

echo ""
echo "=== Results: $PASSED passed, $FAILED failed ==="

if [ "$FAILED" -gt 0 ]; then
  exit 1
fi
