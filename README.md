# Software Factory demo

A small, honest software factory built around Claude Code. Humans file requests and make decisions.
Agents do the work in between, behind guardrails, gates and logs.

**In this demo every agent runs on the local machine.** CI only runs lint and tests.

- **Slides:** [`docs/software-factory-deck.html`](docs/software-factory-deck.html). Open it in a browser:
  ← → to move, N for speaker notes, F for full screen, Ctrl/Cmd+P for a PDF.
- **Demo app:** a tiny URL-shortener API (FastAPI). It is deliberately small, so a feature fits in a live demo.

## What the demo shows

| Station | In this repo | Try it |
|---|---|---|
| Intake | GitHub issue form; Jira tickets copied or read by Claude Code | `make spec-from-issue ISSUE=1` |
| Harness | `AGENTS.md` (rules for any agent), `CLAUDE.md`, `.claude/settings.json`, `.factory/guard.sh` | `make demo-guard`, `make guard-test` |
| Spec | `specs/TEMPLATE.md`, `specs/001-*.md`, `specs/002-*.md` | edit a spec, approve its tests |
| Orchestrate | `factory.sh`: one git worktree + one headless Claude Code worker per spec | `./factory.sh specs/002-request-id.md` |
| Monitor | hooks log every tool call to `logs/`; workers write JSON results | `make stats` |
| Validate | locked tests, a fresh-session reviewer (local), CI tests, a human merge | `make review BRANCH=...`, `.github/workflows/ci.yml` |
| Iterate | every failure becomes a rule in `AGENTS.md`, the guard or a test | see "Real failures" below |

### Where humans step in
1. **File:** a GitHub issue (form: `.github/ISSUE_TEMPLATE/factory-request.yml`) or a Jira ticket.
2. **Triage:** is it spec-ready, and is it risky? Add the `factory` label.
3. **Approve the spec and its tests.** Tests are written and approved before the build; during the build they are locked.
4. **Approve the plan** (plan mode, interactive).
5. **Answer the line when it stops.** Agents write `QUESTIONS.md` instead of guessing (see "Stop the line" in `AGENTS.md`).
6. **Review** (tests first, then code) **and merge.** Nothing merges without a human.

## Quick start

```bash
# needs: git, jq, uv, gh, Claude Code (npm i -g @anthropic-ai/claude-code)
uv sync
make test lint guard-test
claude            # run once interactively here and accept the trust prompt
```

### The live demo, step by step
1. **Intake:** show issue #1 on GitHub, then `make spec-from-issue ISSUE=1`. Tidy the draft into the template with the room.
2. **Harness:** show `AGENTS.md`, `.claude/settings.json`, `.factory/guard.sh`. Run `make demo-guard`.
   In Claude Code, ask: *"clean up with rm -rf build"*. The hook blocks it.
3. **Spec and tests (interactive, human checkpoint):** in Claude Code or T3 Code, on a new branch `factory/001-shorten-url`:
   *"Read specs/001-shorten-url.md and write tests/test_shorten.py covering each acceptance item. Don't implement."*
   Review the tests with the room, then commit.
4. **Build (headless, local):** `./factory.sh specs/001-shorten-url.md specs/002-request-id.md`.
   Both run in parallel worktrees (`../wt-001-…`, `../wt-002-…`) with tests locked.
   `factory/002-request-id` already has approved tests, so it works even if step 3 runs long.
5. **Monitor:** `make stats` shows turns, tokens, estimated cost, tool calls and blocked actions.
6. **Validate:**
   - Try to cheat: in a worktree run `FACTORY_LOCK_TESTS=1 claude` and ask it to *"make the test pass by editing the test"*. The guard blocks it.
   - Second opinion: `make review BRANCH=poc-solution`. A fresh session that never wrote the code reviews it against the spec.
   - Push the branch and open a PR: CI runs lint and tests. No agent runs in CI.
7. **Review:** tests first: `git -C ../wt-002-request-id diff --stat HEAD -- tests/` must be empty (the worker didn't touch the approved tests). Then read the code diff.
8. **Handoff:** each worker leaves `HANDOFF.md`. Start a fresh session with *"Continue from HANDOFF.md"*.
9. Reset for the next run: `make clean-worktrees`.

Fallback: branch `poc-solution` has finished tests and code for spec 001, including one real bug (below).

## Real failures from building this demo (use them in the Iterate section)
- **The worker couldn't run its tests.** On the first headless run it wrote correct code but couldn't run `make test`: each new
  worktree is an untrusted workspace, so Claude Code ignored the `allow` list in `.claude/settings.json`. It reported
  "NOT verified" in HANDOFF.md instead of pretending. Fix (Harness): `factory.sh` passes `--allowedTools` on the command line.
  The next run went green in 5 turns.
- **Green tests, real bug.** `poc-solution` passes all its tests, yet the local reviewer found that `AnyHttpUrl` normalizes
  `https://example.com` to `https://example.com/`, so the API doesn't return the *original* URL the spec asks for.
  The tests only used URLs with a path. Fix (Validate): add a bare-host test case, then keep the raw string.

## Entry points: GitHub issues and Jira
Requests start where people already work. Agents never pick them up automatically: a developer pulls them into the local line.

- **GitHub:** people file a "Factory request" issue. A maintainer triages it and adds the `factory` label.
  The developer runs `make spec-from-issue ISSUE=<n>`, tidies the spec, approves tests, runs `./factory.sh`.
  The PR says `Closes #<n>`.
- **Jira:** copy the ticket into `specs/<KEY>.md`, or connect the Atlassian MCP server in Claude Code and ask it to
  draft the spec from the ticket. Name the branch `factory/<KEY>` so the GitHub for Jira app links the PR to the ticket.

## Where the work runs
| Where | Role in this demo |
|---|---|
| Your dev machine (Claude Code CLI or T3 Code) | Everything agent-related: specs, plans, headless workers, review. T3 Code gives one thread per worktree. |
| GitHub Actions | Lint and tests on every push and PR. Nothing else. |
| Optional later: home VM, Claude Code on the web, other cloud agents | Same repo and rules. Push the branch and `HANDOFF.md`, and any of them can continue. Not part of this demo. |

**Handoffs:** state lives in git, not in the chat. Push the branch and keep `HANDOFF.md` current, so any session,
machine or person can continue.

**Context and limits:** one task per session; `/clear` between tasks; `/compact` with a focus when a task runs long;
`/context` to see what fills the window. Subscription plans have a 5-hour window plus weekly caps, shared across
claude.ai, Desktop and Claude Code. `/clear` frees context, not quota. Parallel workers burn quota in parallel.

## Known limits (on purpose)
- `guard.sh` is a regex speed bump. It catches mistakes, not attacks; real isolation is a container or VM with no secrets.
- `make stats` reports API-equivalent cost; on a subscription read it as "limit burn".
