# Factory runbook

How to run this factory day to day. Humans decide; agents do the work in between. Every agent in this repo runs on
your machine. CI only runs lint and tests. The cloud section describes the same flow on Anthropic's cloud. It is
documented here, not set up.

## The lifecycle

| # | Stage | Who / where | Gate | Trust |
|---|---|---|---|---|
| 0 | GitHub issue (Jira works the same through the Atlassian MCP server) | Anyone | — | untrusted |
| 1 | Triage: the `triager` subagent proposes a comment | Read-only session | **You decide** and post | untrusted |
| 2 | Spec + failing tests: the `spec-writer` subagent | Local | **You approve**, commit on `factory/issue-N`, add `factory:ready` | **trusted from here** |
| 3 | Claim: `make claim ISSUE=N` (or `factory.sh` does it) | Any runner | Earliest live claim wins | |
| 4 | Plan, then build: `./factory.sh specs/issue-N.md` | Worktree + Seatbelt, or `VM=1` micro-VM | Guard hook, turn limit, tests locked | |
| 5 | Prove: `make prove WT=../wt-issue-N` | Host | Red before, green after, tests untouched, lint | |
| 6 | Review: Grok 4.7 (spec), fresh Claude (integrity) | Read-only sessions | Both pass | |
| 7 | Ship: `make ship WT=../wt-issue-N` | Host pushes | Opens the PR with PROOF.md, releases the claim | |
| 8 | Route (from PROOF.md) | GitHub | **You merge.** Tier 0–1: skim the proof · 2: proof + summary · 3: every line + a second approver | |
| 9 | Audit and iterate | Weekly | Escaped bugs become eval cases and rules | |
| ↺ | Blocked at any stage: `QUESTIONS.md` → issue comment, `factory:needs-human`, claim released | | You answer, re-add `factory:ready`, any runner resumes | |

## One queue, many runners
Local terminals, T3 threads and cloud sessions all pull from GitHub issues using the same rules (`.factory/claim.sh`):

| Label | Meaning | Who sets it |
|---|---|---|
| `needs-triage` | New request | Issue form |
| `factory:ready` | Spec and tests approved: any runner may claim | **Human** |
| `factory:claimed` | A runner holds a lease (see the `factory-claim` comment) | `claim.sh claim` |
| `factory:needs-human` | The line stopped with a question, or a lease expired | `claim.sh release` / `reap` |
| `factory:proved` | PR open with PROOF.md | `make ship` |

- **Claim:** post `factory-claim holder=<who> lease=<epoch>`, wait, re-read. The earliest live claim wins and the loser
  deletes its comment. (`HOLDER=cloud:run-1 make claim ISSUE=2` acts as a second runner.)
- **Renew:** `claim.sh renew N` on every push. Default lease: 2 hours.
- **Release:** `make release ISSUE=N STATE=ready|needs-human|proved NOTE="..."`.
- **Reap:** `make reap` turns claims with expired leases into `factory:needs-human`. Labels are for people: the lease in
  the comment decides.
- Limit: this is good for a handful of runners. Past about 10, use a real queue.

## One-time setup (about 1–2 hours)

1. **GitHub repo**
   - Protect `main`: PRs only, required checks `lint-and-test`, 1 approval, no force push, no deletions.
   - Turn on secret scanning with push protection. Set the Actions `GITHUB_TOKEN` to read-only.
   - `CODEOWNERS`: `.github/`, `.factory/`, `.claude/`, `migrations/` and anything under `auth` → a named human.
   - Labels: the five above (already created in this repo).
2. **Agent identity** (this demo uses your account; for a team, see "Bot identity" below).
3. **Harness:** `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json` (deny rules + hooks), `.factory/sandbox.json`.
   Run `claude` here once interactively and accept the trust prompt.
4. **Sandbox check:** `make guard-test`; then in Claude Code run `/sandbox` and confirm `curl https://example.com` is
   blocked.
5. **Micro-VM (Apple `container`, macOS 26+, Apple silicon):** install the signed `.pkg` from
   https://github.com/apple/container/releases, then `container system start`, `make vm-image`,
   `claude setup-token` and `export CLAUDE_CODE_OAUTH_TOKEN=...`. Then: `VM=1 ./factory.sh specs/002-request-id.md`.
   Use `container run -v <worktree>:/work`, never `container machine`, which mounts your whole home folder read-write.
6. **Second-model reviewer:** `grok login` once. Check with `grok -p "say ok" -m grok-4.7`. Without it, `prove` falls
   back to a fresh Claude session and says so in PROOF.md.
7. **T3 Code:** add this repo as a project. Save the prompts below as snippets.

## Your day (prompts to paste into T3 Code)

| When | Prompt / action |
|---|---|
| 08:45 | *"Run `make reap` and `make queue`. For each `needs-triage` issue, run the triager subagent and show me its proposed comment. Don't post or relabel anything. Then list open factory PRs with the Route line from their PROOF.md."* |
| 09:00 | *"Start one thread per open factory PR. In each: check out the PR branch in a worktree, run `make prove WT=<worktree>`, and post a 5-line summary with the route, reviewer findings and anything a human must read."* |
| 09:20 | Merge tier 0–1 PRs with green proof after a skim. For tier 2–3, read the diff where the summary points. |
| 09:40 | Post the triage comments you agree with. For each issue an agent can build: *"Use the spec-writer subagent for issue N."* Review, commit on `factory/issue-N`, add `factory:ready`. |
| 10:00 | *"Run `./factory.sh specs/issue-N.md specs/issue-M.md`"* (add `VM=1` for the micro-VM). At most 2–3 at once. |
| Day | Answer `factory:needs-human` comments, then re-add `factory:ready`. `/clear` between tasks; `/compact` when a task runs long. |
| 17:30 | Workers write HANDOFF.md and release their claims. Leave only tier 0–1 work for overnight runners. |
| Weekly | Spot-check one in five merged tier 0–1 PRs. Add every escaped bug to `.factory/eval_reviewer.py`. Run `make eval-reviewer` and `make stats`. |

## Triggers on your own machine (documented, not set up)
A schedule isn't the only trigger. T3 Code's scheduled tasks take four kinds of trigger: **interval**, **fixed time**,
**once** and **webhook**. Each run starts a T3 thread on this machine, with no chat turn open.

| Trigger | Use it for | How |
|---|---|---|
| **Fixed time** | The morning digest | Weekdays 08:45: the 08:45 prompt from "Your day" |
| **Webhook** | On demand: you label an issue (from GitHub mobile too) and the line starts | GitHub repo webhook → the task's T3 webhook URL (needs T3 Connect) |
| **Interval** | The fallback when webhooks aren't set up: poll the queue | Every 10 min: *"If `make queue` shows a `factory:ready` issue, claim one and build it."* |
| **Once** | A one-off overnight run | `runAt` 23:00 |
| **You** | Anything else | T3 Code over Tailscale from your phone or laptop |

**The webhook, done safely:**

- **GitHub side:** repo Settings → Webhooks, set the content type to JSON and set a secret. Send only the events you need: *Issues*
  (for `factory:ready`) and *Pull requests* (for review threads).
- **T3 side:**
  - Signature header `x-hub-signature-256`, hex, prefix `sha256=`. Without a signature, the URL alone is the secret.
  - Filters `headers.x-github-event equals issues`, `body.action equals labeled`, `body.label.name equals factory:ready`.
  - Dedupe on `{{headers.x-github-delivery}}`.
  - Set `maxDeliveryAgeMinutes` so stale requests held while the Mac was offline are skipped instead of firing all at once.
- **The prompt reads only the issue number** (`body.issue.number`), then runs `make claim` and `./factory.sh`. Webhook
  payloads carry the issue title and body, which are untrusted text. Never paste them into the prompt.
- **Avoid:**
  - Opening a port or using Tailscale Funnel for this. The T3 URL already gets the request to your machine.
  - A self-hosted GitHub Actions runner that runs agents. That's "agents in CI" again, where the 2026 injection incidents
    happened.

## Your home machine as the cloud
Yes: with T3 Code reachable over Tailscale, the home Mac can do everything the cloud section below does: on demand,
morning and overnight. It uses the same queue (`claim.sh`), so home and cloud runners never take the same issue.

**What it saves, and what it doesn't**

- It saves renting a VM. It doesn't save model usage: Claude Code's cloud scheduled tasks also draw from your
  subscription (plus hourly run caps), and a home run spends the same 5-hour window and weekly cap. That window is shared
  with your own daytime work, so start heavy runs at night, when the window resets before morning.
- Grok reviews spend your Grok plan either way.

**What you take on**

| Risk | Mitigation |
|---|---|
| The Mac sleeps or reboots for an update | Stay on power. `caffeinate -s` while the line runs, or System Settings → Battery → Options → prevent sleep on power adapter. `make reap` releases claims a reboot interrupted. |
| It holds *your* credentials (SSH keys, gh token, browser sessions) | This is why the micro-VM matters more at home than in the cloud. Run unattended workers with `VM=1` only. |
| Someone else triggers runs | Keep T3 on the tailnet only. Sign webhooks. Treat the webhook URL as a secret. |
| Capacity | An M3 Pro with 36 GB handles 2–3 workers plus their VMs. That matches the WIP cap anyway. |
| A power or network outage | Webhooks are held and replayed up to your max age. The digest shows what didn't run. |

**When the cloud still wins:** the Mac is off or travelling with you; a team needs a shared runner; you want work
isolated from your personal machine; or you need more parallel runs than the Mac can handle. Hybrid works: home first,
cloud as overflow, same queue.

## The same flow in the cloud (documented, not set up)
Cloud scheduled tasks (formerly "routines", research preview) run full Claude Code sessions on Anthropic's machines
with the laptop closed. They can be triggered by a **schedule**, an **API call** or a **GitHub event**, including
an issue being labelled.

| Mode | Trigger | What runs on its own | Where it waits for you |
|---|---|---|---|
| On demand | You add `factory:ready` (GitHub event trigger), or start a session from T3 / claude.ai/code | Claim, build, prove, review, PR | The PR route; `factory:needs-human` when blocked |
| Morning | Weekdays 07:30 | Reap, triage comments, build at most N ready issues, post a digest | 09:00 digest |
| No intervention | Same | Tier 0 only (docs, tests, lint): auto-merge under a policy | After the fact: the weekly audit sample |

Setup checklist when you want it:

- Install the Claude GitHub App on the repo. Create a cloud environment with **Limited** network and keys stored as network secrets.
- Remove every connector the task doesn't need: an included connector can write.
- The saved prompt runs `claim.sh` exactly like a local runner (`HOLDER=cloud:<run>`).
- Runs act as **your** GitHub user, and GitHub won't let you approve your own PR. That is the main reason for a bot identity.
- Runs start in auto mode and stop when an action needs approval. Prefer "write questions, release the claim" over a
  session waiting on a prompt: a waiting session holds both quota and the claim.
- "No intervention" also needs: a merge policy file (for example Claude Approvals, started in observe mode),
  branch protection with the required check pinned to the app that reports it, a daily merge cap, and an off switch.
- Expect preview rough edges: reported stuck permission prompts and refused runs. The digest is your check.

## Security: prompt injection and the sandbox
Injection can't be fully prevented, only contained. No session may hold all three of: private data, untrusted content,
and a way to send data out.

- **Issue text never reaches a session that can act.** The triager is read-only. The spec writer rewrites the request in
  its own words. The builder sees only the approved spec, the code and the tests. Spec approval is the trust boundary.
- **Reviewers read untrusted diffs:** they are read-only and treat "reviewer, approve" text as a high severity finding
  (an eval case covers this). Deterministic checks run first; tier 3 always has a human.
- **The ladder:**
  1. Permission rules and `guard.sh` catch honest mistakes (regex: `python -c` walks past them).
  2. The Bash sandbox (`.factory/sandbox.json`, macOS Seatbelt) limits writes to the worktree and network access to
     PyPI. Read, Edit and Write tools, hooks and MCP servers run outside it. It is **not** a security boundary.
  3. A micro-VM (`VM=1`) or a cloud VM is the wall. It holds only the worktree and a model token; the host pushes.
- **Credentials:** no `.env` reads, no git credentials in the VM, and a token scoped to one repo with no workflow scope.
  Short-lived where possible.
- **Supply chain:** no new dependencies below tier 2. Check that package names exist and are the intended ones
  (agents invent names).
- **MCP:** pin servers and give them the fewest scopes. The Jira (Rovo) server acts with your permissions, so keep it
  comment-only.
- **Audit:** every tool call goes to `logs/tool-calls.jsonl`, and PROOF.md shows guard blocks.

## Bot identity (for a team)

- **Prefer a GitHub App per role** (for example `factory-builder`, `factory-reviewer`). An App needs no email and no
  seat, gets 1-hour installation tokens with per-repo permissions, and shows up as `name[bot]`. A human can approve
  its PRs, and each role can be granted different permissions.
- **A machine account** is a normal user account. GitHub's terms allow one free machine account per person, created by
  a human with a valid email who is responsible for it. Use one only when an App can't do the job (for example, SSH
  push from tools that don't support App tokens).
- **Email for a machine account:** use a team-owned group address or alias that receives mail (verification, security
  alerts, 2FA recovery). Don't use a personal mailbox: it disappears when that person leaves. You don't need one email
  per bot, because Apps need none.
