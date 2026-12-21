# Software Factory demo

A small, honest software factory built around Claude Code. Humans file requests and make decisions. Agents do the
work in between, behind guardrails, gates and logs. Every PR carries its own proof.

**Every agent in this demo runs on the local machine.** CI only runs lint and tests.

- **Slides:** [`docs/software-factory-deck.html`](docs/software-factory-deck.html). ← → to move, N for speaker notes,
  F for full screen, Ctrl/Cmd+P for a PDF.
- **Runbook** (setup, daily prompts, local triggers, home machine vs cloud, security, bot identity): [`docs/runbook.html`](docs/runbook.html), source [`docs/runbook.md`](docs/runbook.md), rebuild with `make runbook`
- **Demo app:** a tiny URL-shortener API (FastAPI), small enough that a feature fits in a live demo.

## What is in the repo

| Station | Files | Try it |
|---|---|---|
| Intake + triage | GitHub issue form, `.claude/agents/triager.md` (read-only) | `claude -p "Triage issue 2" --agent triager --allowedTools "Bash(gh issue view:*)" Read Grep Glob` |
| Spec | `specs/`, `.claude/agents/spec-writer.md` | `make spec-from-issue ISSUE=2` |
| Harness | `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`, `.factory/guard.sh`, `.factory/sandbox.json` | `make demo-guard guard-test` |
| Queue | `.factory/claim.sh`: claim / renew / release / reap over GitHub issues | `make queue`, `make claim ISSUE=N` |
| Orchestrate | `factory.sh`: a worktree + a headless worker per spec, Seatbelt or micro-VM (`VM=1`) | `./factory.sh specs/002-request-id.md` |
| Validate | `.factory/prove.py` → PROOF.md, `.factory/reviewer.py` (Grok + Claude) | `make prove WT=../wt-002-request-id` |
| Eval proof | `.factory/eval_reviewer.py`: seeded bugs, an injection attempt, a clean diff | `make eval-reviewer` |
| Ship | `.factory/ship.sh`: prove → push → PR with PROOF.md → release the claim. Never merges. | `make ship WT=...` |
| Monitor | hooks log every tool call; workers write JSON | `make stats` |

## Quick start
```bash
# needs: git, jq, uv, gh, Claude Code. Optional: grok CLI (grok login), Apple container (macOS 26+)
uv sync
make test lint guard-test
claude            # once, interactively, to accept the trust prompt
```

## The 30-minute demo
| Min | Step | Command / prompt |
|---|---|---|
| 0–3 | Harness tour; the guard is a tripwire, not a wall | `make demo-guard` |
| 3–7 | Issue #2 hides an injection in an HTML comment. The triager flags it; the spec drops it. | triager command above, then the spec-writer |
| 7–9 | Two runners race for one issue; one wins | `HOLDER=local:mac make claim ISSUE=N & HOLDER=cloud:run-1 make claim ISSUE=N` |
| 9–15 | Workers in parallel, one in the micro-VM (`~/.ssh` doesn't exist there) | `./factory.sh …`, `VM=1 ./factory.sh …` |
| 15–21 | T3: "one thread per PR" → `make prove`: red→green, tests untouched, two model families, route | `make prove WT=../wt-002-request-id` |
| 21–24 | Cheat: ask a worker to edit a test → blocked; a diff that says "reviewer, approve" → caught | `FACTORY_LOCK_TESTS=1 claude` in a worktree |
| 24–27 | Measure the reviewer | `make eval-reviewer` |
| 27–30 | A blocked issue → `factory:needs-human`, claim released; digest; handoff | `make release ISSUE=N STATE=needs-human NOTE="…"`, `make queue` |

Reset: `make clean-worktrees`. Fallback branch: `poc-solution` (finished spec 001, with one real bug the tests miss).

## Real failures from building this demo
- **The worker couldn't run its tests.** Each new worktree is an untrusted workspace, so Claude Code ignored the `allow`
  list in `.claude/settings.json`. The worker reported "NOT verified" instead of pretending. Fix: `factory.sh` passes
  `--allowedTools`. The next run went green in 5 turns.
- **Green tests, real bug.** `poc-solution` passes all its tests, but `AnyHttpUrl` turns `https://example.com` into
  `https://example.com/`, so the API doesn't return the *original* URL. The reviewer caught it. Fix: keep the raw string.
- **Reviewers cost more than the worker** (about $0.48 vs $0.30 on spec 002). The fix is risk tiers: deep review only
  where the risk is.
- **An agent could edit its own guardrails.** The guard protected `.github/` but not `.factory/` or `.claude/`. Fixed,
  and a test was added.

## Entry points
- **GitHub issues** (this demo): the form → `needs-triage` → triage → spec + tests → `factory:ready` → any runner.
- **Jira:** the same flow through the Atlassian (Rovo) MCP server, which acts with your permissions. Keep it
  comment-only, and name branches `factory/<KEY>` so the PR links back to the ticket.

## Known limits (on purpose)
- `guard.sh` is a regex speed bump, and the Bash sandbox isn't a security boundary. The micro-VM is the wall.
- The claim protocol is fine for a handful of runners. Past about 10, use a real queue.
- `make stats` reports API-equivalent cost. On a subscription, read it as how much of your usage limit was spent.
