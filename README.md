# Software Factory demo

A small, honest software factory built around Claude Code. Humans file requests and make decisions.
Agents do the work in between, behind guardrails, gates and logs.

- **Slides:** [`docs/software-factory-deck.html`](docs/software-factory-deck.html). Open it in a browser:
  ← → to move, N for speaker notes, F for full screen, Ctrl/Cmd+P for a PDF.
- **Demo app:** a tiny URL-shortener API (FastAPI). It is deliberately small, so a feature fits in a live demo.

## What the demo shows

| Station | In this repo | Try it |
|---|---|---|
| Harness | `AGENTS.md` (rules for any agent), `CLAUDE.md`, `.claude/settings.json`, `.factory/guard.sh` | `make demo-guard`, `make guard-test` |
| Spec | `specs/TEMPLATE.md`, `specs/001-*.md`, `specs/002-*.md`, GitHub issue form | open a "Factory request" issue |
| Orchestrate | `factory.sh`: one git worktree + one headless Claude Code worker per spec | `./factory.sh specs/002-request-id.md` |
| Monitor | hooks log every tool call to `logs/`; workers write JSON results | `make stats` |
| Validate | locked tests, `make lint`/`make test`, CI, a fresh-session reviewer, a human merge | `.github/workflows/` |
| Iterate | every failure becomes a rule in `AGENTS.md`, the guard or a test | see "A real failure" below |

### Where humans step in
1. **File:** a GitHub issue (form: `.github/ISSUE_TEMPLATE/factory-request.yml`) or a Jira ticket.
2. **Approve the spec and its tests.** Tests are written and approved before the build; during the build they are locked.
3. **Approve the plan** (plan mode, interactive).
4. **Answer the line when it stops.** Agents write `QUESTIONS.md` instead of guessing (see "Stop the line" in `AGENTS.md`).
5. **Review** (tests first, then code) **and merge.** Nothing merges without a human.

## Quick start (your dev machine)

```bash
# needs: git, jq, uv, Claude Code (npm i -g @anthropic-ai/claude-code)
uv sync
make test lint guard-test
claude            # run once interactively here and accept the trust prompt
```

### The live demo, step by step
1. **Harness:** show `AGENTS.md`, `.claude/settings.json`, `.factory/guard.sh`. Run `make demo-guard`.
   In Claude Code, ask: *"clean up with rm -rf build"*. The hook blocks it.
2. **Spec + tests (interactive, human checkpoint):** in Claude Code or T3 Code, on a new branch `factory/001-shorten-url`:
   *"Read specs/001-shorten-url.md and write tests/test_shorten.py covering each acceptance item. Don't implement."*
   Review the tests with the room, then commit.
3. **Build (headless):** `./factory.sh specs/001-shorten-url.md specs/002-request-id.md`.
   Both run in parallel worktrees (`../wt-001-…`, `../wt-002-…`) with tests locked.
   `factory/002-request-id` already has approved tests, so it works even if step 2 runs long.
4. **Monitor:** `make stats` shows turns, tokens, estimated cost, tool calls and blocked actions.
5. **Validate:** try to cheat. In a worktree, ask the agent to *"make the test pass by editing the test"* with
   `FACTORY_LOCK_TESTS=1 claude`. The guard blocks the edit.
6. **Review:** `git -C ../wt-002-request-id diff`. Tests first: `git diff --stat factory/002-request-id -- tests/` should be empty.
7. **Handoff:** each worker leaves `HANDOFF.md`. Start a fresh session with *"Continue from HANDOFF.md"*.
8. Reset for the next run: `make clean-worktrees`.

Fallback: branch `poc-solution` has finished tests and code for spec 001.

## A real failure, and the fix (use it in the Iterate section)
On the first headless run, the worker wrote correct code but **could not run `make test`**. Each new worktree
is an untrusted workspace, so Claude Code ignored the `allow` list in `.claude/settings.json`. The worker reported
it honestly in HANDOFF.md ("NOT verified"). Fix: `factory.sh` now passes `--allowedTools` on the command line.
That is the Iterate loop: spot it, trace it to a station (Harness), fix the line, re-run. The next run went green
in 5 turns.

## Entry points: GitHub issues and Jira

**GitHub:** people file a "Factory request" issue. A maintainer triages it (is it spec-ready? any risk boxes ticked?)
and adds the `factory` label. `.github/workflows/factory.yml` builds it, runs the gates and opens a PR that closes the issue.
Only people with triage access can add labels, which is what stops strangers from triggering the agent.

**Jira:** add an Automation rule: *When: issue transitioned to "Ready for factory"* → *Then: Send web request*.

```
POST https://api.github.com/repos/santhosh-dc/software-factory/dispatches
Authorization: Bearer <fine-grained token: this repo, Contents read/write>
Accept: application/vnd.github+json

{"event_type": "factory",
 "client_payload": {"key": "{{issue.key}}",
                    "summary": {{issue.summary.jsonEncode}},
                    "spec": {{issue.description.jsonEncode}}}}
```

The PR branch is `factory/<JIRA-KEY>`, so the GitHub for Jira app links it to the ticket automatically.

**Secrets for the cloud line:** `ANTHROPIC_API_KEY`, or `CLAUDE_CODE_OAUTH_TOKEN` from `claude setup-token` for a subscription.
Without one the workflows fail at the Claude step, which is safe.

## Working on other machines

| Where | Setup | Notes |
|---|---|---|
| Dev machine | Claude Code CLI or T3 Code | Interactive work: specs, plans, review. T3 Code gives one thread per worktree. |
| Home server / VM | `git clone`, `uv sync`, Claude Code, run inside `tmux` | Always on. Use a deploy key, not your personal SSH key. Keep secrets off it. |
| Claude Code on the web | claude.ai/code, pick this repo; setup script: `uv sync` | Pull a session back to your laptop with `claude --teleport` (clean tree, pushed branch). |
| Amp orbs, other cloud agents | Point them at the repo | `AGENTS.md` is the shared rulebook; Claude-only hooks won't run there, so CI gates matter more. |
| GitHub / Jira | `factory.yml`, `review.yml` | Event-driven, unattended. Always ends in a PR for a human. |

**Handoffs:** state lives in git, not in the chat. Push the branch and keep `HANDOFF.md` current, so any session,
machine or person can continue.

**Context and limits:** one task per session; `/clear` between tasks; `/compact` with a focus when a task runs long;
`/context` to see what fills the window. Subscription plans have a 5-hour window plus weekly caps, shared across
claude.ai, Desktop and Claude Code. `/clear` frees context, not quota. Parallel workers burn quota in parallel.

## Known limits (on purpose)
- `guard.sh` is a regex speed bump. It catches mistakes, not attacks; real isolation is a container or VM with no secrets.
- `make stats` reports API-equivalent cost; on a subscription read it as "limit burn".
- The cloud workflows are examples and have not been run in this repo yet; add a secret and label an issue to try them.
