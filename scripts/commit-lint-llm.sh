#!/usr/bin/env bash
# commit-msg hook: an LLM review of the commit message and the added comment and doc lines,
# against scripts/commit-lint-llm.md. It only warns, never blocks, so whoever commits (a person
# or a coding agent) reads the findings and amends. Off with COMMIT_LLM_LINT=off; skipped
# without the `claude` CLI or when the review takes longer than COMMIT_LLM_LINT_TIMEOUT seconds.
set -uo pipefail
[ "${COMMIT_LLM_LINT:-warn}" = off ] && exit 0
command -v claude >/dev/null 2>&1 || exit 0
msg_file=${1:?usage: commit-lint-llm.sh COMMIT_MSG_FILE}
root=$(git rev-parse --show-toplevel)
rules=$(cat "$root/scripts/commit-lint-llm.md")
message=$(grep -v '^#' "$msg_file")
added=$(git diff --cached -U0 --no-color -- . ':(exclude)scripts/commit-lint-llm.md' | grep -E '^(\+\+\+ |\+[^+])' | head -n 600)
input=$(printf 'COMMIT MESSAGE:\n%s\n\nADDED LINES (diff, files marked +++):\n%s\n' "$message" "$added")
reply=$(printf '%s' "$input" | timeout "${COMMIT_LLM_LINT_TIMEOUT:-90}" claude -p \
  --strict-mcp-config --mcp-config '{"mcpServers":{}}' \
  --disallowedTools 'Bash Edit Write Read Glob Grep WebFetch WebSearch Task' \
  --append-system-prompt "$rules" \
  "Review this commit by the rules. Reply as the rules say." 2>/dev/null) || exit 0
case "$(printf '%s' "$reply" | head -n 1 | tr -d '[:space:]')" in
  OK | '') exit 0 ;;
esac
printf 'commit-lint-llm (warning only, scripts/commit-lint-llm.md): consider amending\n%s\n' "$reply" >&2
exit 0
