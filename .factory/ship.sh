#!/usr/bin/env bash
# make ship WT=../wt-<id>: prove, commit, push, open the PR with PROOF.md as its body, release the claim.
# It never merges: the route in PROOF.md says who does.
set -euo pipefail
wt=${1:?usage: ship.sh ../wt-<id>}
root=$PWD
uv run python .factory/prove.py "$wt" || { echo "proof failed: nothing shipped"; exit 1; }
cd "$wt"
branch=$(git branch --show-current); id=${branch#factory/}; issue=${id#issue-}
git add -A && git commit -qm "$id: implement spec (see PROOF.md)" && git push -qu origin HEAD
body=$(cat PROOF.md)
[[ $issue != "$id" ]] && body="Closes #$issue"$'\n\n'"$body"
gh pr create --base main --title "$(head -1 "$root/specs/$id.md" | sed 's/^# //')" --body "$body"
if [[ $issue != "$id" ]]; then (cd "$root" && .factory/claim.sh release "$issue" proved); fi
