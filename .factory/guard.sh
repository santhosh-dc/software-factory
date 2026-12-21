#!/usr/bin/env bash
# Claude Code PreToolUse hook. Exit 2 = block; stderr is shown to the agent.
# ponytail: a regex speed bump that catches mistakes, not attacks
# (find -delete or a python one-liner walk past it). Real isolation = a container or VM with no secrets.
set -uo pipefail

input=$(cat)
tool=$(jq -r '.tool_name // ""' <<<"$input")
cmd=$(jq -r '.tool_input.command // ""' <<<"$input")
path=$(jq -r '.tool_input.file_path // .tool_input.notebook_path // ""' <<<"$input")
locked=${FACTORY_LOCK_TESTS:-0}

block() {
  local log_dir=${FACTORY_LOG_DIR:-${CLAUDE_PROJECT_DIR:-.}/logs}
  mkdir -p "$log_dir"
  jq -nc --arg tool "$tool" --arg why "$1" \
    '{ts: (now | todate), event: "blocked", tool: $tool, why: $why}' >>"$log_dir/tool-calls.jsonl"
  echo "Blocked by factory guard: $1. If you really need this, stop and write QUESTIONS.md." >&2
  exit 2
}

case "$tool" in
  Bash)
    grep -Eq 'rm +-[A-Za-z]*[rf]|git +push +.*(--force|-f( |$))|git +reset +--hard|\.env([^A-Za-z]|$)|curl[^|]*\| *(ba|z)?sh' <<<"$cmd" &&
      block "risky command: $cmd"
    [[ $locked == 1 ]] && grep -Eq '(sed +-i|rm |mv |>).*tests/' <<<"$cmd" &&
      block "tests are locked during the build phase: $cmd"
    ;;
  Read | Edit | Write | MultiEdit | NotebookEdit)
    [[ $path =~ (^|/)\.env ]] && block "secret file: $path"
    if [[ $tool != Read ]]; then
      [[ $path =~ (^|/)(\.github|\.factory|\.claude|migrations)/ ]] && block "protected path: $path"
      [[ $locked == 1 && $path =~ (^|/)tests/ ]] && block "tests are locked during the build phase: $path"
    fi
    ;;
esac
exit 0
