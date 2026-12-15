#!/usr/bin/env bash
# commit-msg hook: an LLM review of the commit message and the added comment and doc lines,
# against scripts/commit-lint-llm.md. It only warns, never blocks, so whoever commits (a person
# or a coding agent) reads the findings and amends.
#
# The model is reached through whichever harness is at hand:
#   COMMIT_LLM_LINT_CMD      a shell command that reads the prompt on stdin and prints the reply,
#                            e.g. 'llm -m gpt-4o-mini' or 'opencode run --archived "$(cat)"';
#   COMMIT_LLM_LINT_HARNESS  one of claude, codex, gemini, opencode, llm, ollama;
#   otherwise the first of those found on PATH (ollama only with COMMIT_LLM_LINT_MODEL).
# Off with COMMIT_LLM_LINT=off; skipped when no harness is found or the review takes longer
# than COMMIT_LLM_LINT_TIMEOUT seconds (default 90).
set -uo pipefail
[ "${COMMIT_LLM_LINT:-warn}" = off ] && exit 0
msg_file=${1:?usage: commit-lint-llm.sh COMMIT_MSG_FILE}
root=$(git rev-parse --show-toplevel)
rules_file="$root/scripts/commit-lint-llm.md"
harnesses="claude codex gemini opencode llm ollama"

# harness NAME: run it with the prompt on stdin
harness() {
  case "$1" in
    claude) claude -p --strict-mcp-config --mcp-config '{"mcpServers":{}}' \
      --disallowedTools 'Bash Edit Write Read Glob Grep WebFetch WebSearch Task' ;;
    codex) codex exec --skip-git-repo-check "$(cat)" ;;
    gemini) gemini -p "$(cat)" ;;
    opencode) opencode run --archived "$(cat)" ;;
    llm) llm ;;
    ollama) ollama run "${COMMIT_LLM_LINT_MODEL:?}" ;;
    *) return 127 ;;
  esac
}

if [ -n "${COMMIT_LLM_LINT_CMD:-}" ]; then
  run=(sh -c "$COMMIT_LLM_LINT_CMD")
else
  name=${COMMIT_LLM_LINT_HARNESS:-}
  if [ -z "$name" ]; then
    for h in $harnesses; do
      [ "$h" = ollama ] && [ -z "${COMMIT_LLM_LINT_MODEL:-}" ] && continue
      command -v "$h" >/dev/null 2>&1 && { name=$h; break; }
    done
  fi
  [ -n "$name" ] && command -v "$name" >/dev/null 2>&1 || exit 0
  run=(bash -c 'harness "$1"' _ "$name")
fi

message=$(grep -v '^#' "$msg_file")
added=$(git diff --cached -U0 --no-color -- . ':(exclude)scripts/commit-lint-llm.md' |
  grep -E '^(\+\+\+ |\+[^+])' | head -n 600)
prompt=$(printf '%s\n\nReview this commit by the rules above. Reply exactly as they say.\n\nCOMMIT MESSAGE:\n%s\n\nADDED LINES (diff, files marked +++):\n%s\n' \
  "$(cat "$rules_file")" "$message" "$added")
export -f harness
reply=$(printf '%s' "$prompt" | timeout "${COMMIT_LLM_LINT_TIMEOUT:-90}" "${run[@]}" 2>/dev/null) || exit 0
# A reply without a FLAG line is a pass: chatter around an OK must not warn.
printf '%s\n' "$reply" | grep -q '^[[:space:]]*FLAG' || exit 0
printf 'commit-lint-llm (warning only, scripts/commit-lint-llm.md): consider amending\n%s\n' \
  "$(printf '%s\n' "$reply" | sed -n '/^[[:space:]]*FLAG/,$p')" >&2
exit 0
