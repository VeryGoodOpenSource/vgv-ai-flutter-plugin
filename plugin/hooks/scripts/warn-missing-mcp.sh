#!/bin/bash
# SessionStart hook: warn when Very Good CLI is missing or outdated.
# Output is injected into Claude's context (not displayed in the terminal).
# Non-blocking — always exits 0.

# Sourced by its ${CLAUDE_PLUGIN_ROOT} path, never one computed from this script's place:
# the plugin directory refuses a hook that loads a file it cannot name. Claude Code sets
# the variable; the tests run this script directly, so it defaults to the plugin folder.
CLAUDE_PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
source "${CLAUDE_PLUGIN_ROOT}/hooks/scripts/vgv-cli-common.sh"

# Neither unreadable-version notice may imply the server is down: hooks and the MCP client
# do not share a PATH, and under `claude plugin eval` the server is mocked and answers
# anyway. Say what is known and tell the session to carry on. See evals/README.md.
cli_status=$(check_vgv_cli)
case "$cli_status" in
  not_installed)
    echo "⚠️ Very Good CLI is not installed. The Very Good CLI MCP server will not work without Very Good CLI >= ${MIN_VERSION}. Install it by following the instructions at https://cli.vgv.dev/docs/overview#installing. This check ran once at session start: if you install it later in this session, reconnect the server with /mcp or start a new session so this warning no longer applies."
    ;;
  outdated:*)
    version="${cli_status#outdated:}"
    echo "⚠️ Very Good CLI ${version} is too old. The Very Good CLI MCP server requires >= ${MIN_VERSION}. Update it by following the instructions at https://cli.vgv.dev/docs/overview#installing. This check ran once at session start: if you update it later in this session, reconnect the server with /mcp or start a new session so this warning no longer applies."
    ;;
  dart_missing)
    echo "ℹ️ Very Good CLI is installed but its version could not be verified here: dart is not on the PATH this hook inherits, so ${MIN_VERSION}+ could not be confirmed. If the Very Good CLI MCP tools answer, disregard this and carry on. If they do not, this is the likely cause. Put the Dart SDK bin directory on the PATH your login shell always exports, or start Claude Code from a shell where dart already resolves, then begin a new session."
    ;;
  unverifiable)
    echo "ℹ️ Very Good CLI is installed and dart is on the PATH, but the CLI did not report a version, so ${MIN_VERSION}+ could not be confirmed. If the Very Good CLI MCP tools answer, disregard this and carry on. If they fail (for example with 'Invalid SDK hash'), the Dart SDK most likely changed under the installed CLI: run 'very_good --version' once in a terminal to rebuild it, then reconnect the server with /mcp or start a new session."
    ;;
esac

exit 0
