#!/usr/bin/env bash
# factory.sh: one git worktree + one headless Claude Code worker per spec, in parallel.
# usage: ./factory.sh [specs/NNN-name.md | specs/issue-N.md ...]   (default: the first $MAX numbered specs)
#        VM=1 ./factory.sh ...   run each worker inside an Apple `container` micro-VM (make vm-image first)
# Build phase: the spec's tests must already be approved and committed on branch factory/<spec-name>.
# specs/issue-N.md: the worker first claims GitHub issue N (.factory/claim.sh); a lost claim skips it.
set -euo pipefail

MAX=${MAX:-2}        # your review is the bottleneck
TURNS=${TURNS:-40}   # stops a confused worker from looping
# The allowlist is passed on the command line because each new worktree is an untrusted
# workspace, and Claude Code ignores .claude/settings.json "allow" rules there. Hooks still run.
TOOLS=("Bash(make test)" "Bash(make lint)" "Bash(uv run pytest:*)")
root=$PWD
export FACTORY_LOG_DIR="$root/logs" FACTORY_LOCK_TESTS=1
mkdir -p logs

specs=("$@")
# shellcheck disable=SC2207  # spec names have no spaces; works on macOS bash 3.2
[[ ${#specs[@]} -gt 0 ]] || specs=($(ls specs/[0-9]*.md | head -n "$MAX"))

for spec in "${specs[@]}"; do
  id=$(basename "$spec" .md)
  issue=${id#issue-}
  if [[ $issue != "$id" ]] && ! .factory/claim.sh claim "$issue"; then
    echo "skipping $id"; continue
  fi
  # reuse the spec's branch (where its tests were approved) or start a new one
  git worktree add -q "../wt-$id" "factory/$id" 2>/dev/null ||
    git worktree add -q -b "factory/$id" "../wt-$id"
  # The worker sees the approved spec only: never the raw issue text (that is where injections live).
  PROMPT="Implement this spec. Follow AGENTS.md. Before you stop, update HANDOFF.md.

$(cat "$root/$spec")"
  (
    cd "../wt-$id"
    if [[ ${VM:-0} == 1 ]]; then
      # Wall: a micro-VM that holds only this worktree, the logs folder and a model token.
      container run --rm -v "$PWD:/work" -v "$root/logs:/logs" -w /work \
        -e CLAUDE_CODE_OAUTH_TOKEN -e PROMPT="$PROMPT" -e FACTORY_LOG_DIR=/logs -e FACTORY_LOCK_TESTS=1 \
        factory-worker sh -c 'uv sync -q && claude -p "$PROMPT" --settings .factory/sandbox.json \
          --permission-mode acceptEdits --max-turns '"$TURNS"' --output-format json \
          --allowedTools "Bash(make test)" "Bash(make lint)" "Bash(uv run pytest:*)"'
    else
      # Seatbelt: Bash may write only inside the worktree and reach only the allowed domains.
      uv sync -q && claude -p "$PROMPT" --settings "$root/.factory/sandbox.json" \
        --permission-mode acceptEdits --max-turns "$TURNS" --output-format json --allowedTools "${TOOLS[@]}"
    fi >"$root/logs/$id.json" 2>"$root/logs/$id.err"
    # Stop the line: questions go back to the issue and the claim is released for whoever answers.
    if [[ $issue != "$id" && -s QUESTIONS.md ]]; then
      "$root/.factory/claim.sh" release "$issue" needs-human "$(cat QUESTIONS.md)"
    fi
  ) &
  echo "started $id in ../wt-$id"
done

wait
git worktree list
echo "Next: make prove WT=../wt-<id>, then make ship WT=../wt-<id> (opens the PR, releases the claim)."
