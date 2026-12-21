#!/usr/bin/env bash
# claim.sh: one GitHub-issue work queue that local and cloud runners share.
#   claim N            take issue N (must be labelled factory:ready); exit 1 if someone else has it
#   renew N            extend my lease (call on every push, or let the lease run out)
#   release N STATE    give it back: STATE = ready | needs-human | proved   (optional note as 3rd arg)
#   reap               release every claim whose lease ran out -> factory:needs-human
# A claim is an issue comment "factory-claim holder=<who> lease=<epoch>". The earliest live claim wins:
# claim, wait, re-read, and the loser deletes its comment. Labels are for humans; the lease decides.
# ponytail: comment-based lock is fine for a handful of runners; use a real queue past ~10.
set -euo pipefail
LEASE=${LEASE:-7200}
HOLDER=${HOLDER:-local:$(hostname -s)}
cmd=${1:?usage: claim.sh claim|renew|release|reap N [STATE] [note]}
n=${2:-}
now=$(date +%s)
api="repos/{owner}/{repo}/issues"

live() { # "commentId holder" for live claims on issue $1 after its last release, oldest first
  gh api "$api/$1/comments?per_page=100" --jq "
    (map(.body | startswith(\"factory-release\")) | rindex(true) // -1) as \$r
    | .[(\$r + 1):][] | select(.body | startswith(\"factory-claim \"))
    | (.body | capture(\"holder=(?<h>\\\\S+) lease=(?<l>[0-9]+)\")) as \$c
    | select((\$c.l | tonumber) > $now) | \"\(.id) \(\$c.h)\""
}

mine() { live "$1" | awk -v h="$HOLDER" '$2 == h {print $1}'; }

case $cmd in
claim)
  gh issue view "$n" --json labels -q '.labels[].name' | grep -qx 'factory:ready' ||
    { echo "issue $n is not factory:ready"; exit 1; }
  [[ -z $(live "$n") ]] || { echo "issue $n already claimed: $(live "$n" | head -1)"; exit 1; }
  gh issue comment "$n" --body "factory-claim holder=$HOLDER lease=$((now + LEASE))" >/dev/null
  sleep "${SETTLE:-4}" # let a racing runner's comment land, then the earliest one wins
  winner=$(live "$n" | head -1 | cut -d' ' -f2)
  if [[ $winner != "$HOLDER" ]]; then
    for id in $(mine "$n"); do gh api -X DELETE "repos/{owner}/{repo}/issues/comments/$id"; done
    echo "lost issue $n to $winner"; exit 1
  fi
  gh issue edit "$n" --add-label factory:claimed --remove-label factory:ready --add-assignee @me >/dev/null
  echo "claimed issue $n as $HOLDER until $(date -r $((now + LEASE)) +%H:%M)"
  ;;
renew)
  id=$(mine "$n" | head -1)
  [[ -n $id ]] || { echo "no live claim of mine on $n"; exit 1; }
  gh api -X PATCH "repos/{owner}/{repo}/issues/comments/$id" \
    -f body="factory-claim holder=$HOLDER lease=$((now + LEASE))" >/dev/null && echo "renewed $n"
  ;;
release)
  state=${3:?release N ready|needs-human|proved [note]}
  gh issue comment "$n" --body "factory-release holder=$HOLDER state=$state${4:+
$4}" >/dev/null
  gh issue edit "$n" --remove-label factory:claimed --add-label "factory:$state" --remove-assignee @me >/dev/null
  echo "released issue $n -> factory:$state"
  ;;
reap)
  for i in $(gh issue list --label factory:claimed --json number -q '.[].number'); do
    [[ -z $(live "$i") ]] && HOLDER=reaper "$0" release "$i" needs-human "Lease expired: the runner stopped without releasing. Check the branch and HANDOFF.md."
  done
  echo "reaped"
  ;;
*) echo "unknown command $cmd"; exit 1 ;;
esac
