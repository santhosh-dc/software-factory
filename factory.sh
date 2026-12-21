#!/usr/bin/env bash
# factory.sh: one git worktree + one headless Claude Code worker per spec, in parallel.
# usage: ./factory.sh [specs/NNN-name.md ...]    (default: the first $MAX numbered specs)
# Build phase: the spec's tests must already be approved and committed on branch factory/<spec-name>.
set -euo pipefail

MAX=${MAX:-2}        # your review is the bottleneck
TURNS=${TURNS:-40}   # stops a confused worker from looping
# The allowlist is passed on the command line because each new worktree is an untrusted
# workspace, and Claude Code ignores .claude/settings.json "allow" rules there. Hooks still run.
root=$PWD
export FACTORY_LOG_DIR="$root/logs" FACTORY_LOCK_TESTS=1
mkdir -p logs

specs=("$@")
# shellcheck disable=SC2207  # spec names have no spaces; works on macOS bash 3.2
[[ ${#specs[@]} -gt 0 ]] || specs=($(ls specs/[0-9]*.md | head -n "$MAX"))

for spec in "${specs[@]}"; do
  id=$(basename "$spec" .md)
  # reuse the spec's branch (where its tests were approved) or start a new one
  git worktree add -q "../wt-$id" "factory/$id" 2>/dev/null ||
    git worktree add -q -b "factory/$id" "../wt-$id"
  (
    cd "../wt-$id" && uv sync -q &&
      claude -p "Implement this spec. Follow AGENTS.md. Before you stop, update HANDOFF.md.

$(cat "$root/$spec")" \
        --permission-mode acceptEdits --max-turns "$TURNS" --output-format json \
        --allowedTools "Bash(make test)" "Bash(make lint)" "Bash(uv run pytest:*)" "Bash(git diff:*)" \
        >"$root/logs/$id.json" 2>"$root/logs/$id.err"
  ) &
  echo "started $id in ../wt-$id"
done

wait
git worktree list
echo "Next: make stats, then review each factory/* branch, tests first."
