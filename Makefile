.PHONY: test lint run stats guard-test demo-guard clean-worktrees spec-from-issue prove eval-reviewer ship claim release reap queue vm-image runbook

test:
	uv run pytest -q

lint:
	uv run ruff check .

run:
	uv run uvicorn app.main:app --reload

stats:
	uv run python .factory/stats.py

guard-test:
	./.factory/test_guard.sh

# The slide 10 demo without an agent: feed the hook what Claude Code would send.
demo-guard:
	@echo '{"tool_name":"Bash","tool_input":{"command":"rm -rf /"}}' | FACTORY_LOG_DIR=logs ./.factory/guard.sh; echo "exit code: $$? (2 = blocked)"

# Intake: turn GitHub issue N into a local spec draft. A human edits and approves it before the build.
spec-from-issue:
	@test -n "$(ISSUE)" || (echo "usage: make spec-from-issue ISSUE=12" && exit 1)
	gh issue view $(ISSUE) --json number,title,body -q '"# issue-\(.number) · \(.title)\n\n\(.body)"' > specs/issue-$(ISSUE).md
	@echo "wrote specs/issue-$(ISSUE).md: edit it to match specs/TEMPLATE.md, then write and approve its tests"

# Proof-carrying PR: red->green, tests untouched, lint, two independent reviewer sessions, risk route -> PROOF.md
# REVIEW=0 skips the reviewer sessions (fast, free).
prove:
	@test -n "$(WT)" || (echo "usage: make prove WT=../wt-002-request-id [REVIEW=0]" && exit 1)
	uv run python .factory/prove.py $(WT) $(if $(filter 0,$(REVIEW)),--no-review,)

# Eval proof for the reviewer: seed bugs the tests miss, check the reviewer catches them.
eval-reviewer:
	uv run python .factory/eval_reviewer.py

# Prove, commit, push, open the PR (PROOF.md is the body), release the claim. Never merges.
ship:
	@test -n "$(WT)" || (echo "usage: make ship WT=../wt-issue-2" && exit 1)
	./.factory/ship.sh $(WT)

# The shared work queue (GitHub issues). HOLDER=cloud:run-1 make claim ISSUE=2 to act as another runner.
claim:
	./.factory/claim.sh claim $(ISSUE)
release:
	./.factory/claim.sh release $(ISSUE) $(STATE) "$(NOTE)"
reap:
	./.factory/claim.sh reap
queue:
	@for l in needs-triage factory:ready factory:claimed factory:needs-human factory:proved; do \
	  echo "$$l:"; gh issue list --label $$l --json number,title -q '.[] | "  #\(.number) \(.title)"'; done

# Worker image for Apple `container` micro-VMs (macOS 26+, Apple silicon). Then: VM=1 ./factory.sh specs/issue-2.md
vm-image:
	container build -t factory-worker -f .factory/vm/Containerfile .factory/vm

# docs/runbook.md -> docs/runbook.html (one self-contained page, opens in T3 Code's browser)
runbook:
	tail -n +2 docs/runbook.md | pandoc -f markdown -s --toc --toc-depth=2 --embed-resources -c docs/runbook.css \
	  --metadata title="Factory runbook" -o docs/runbook.html

# Remove the ../wt-* worktrees factory.sh created (branches are kept).
clean-worktrees:
	@for w in ../wt-*; do [ -d "$$w" ] && git worktree remove --force "$$w" && echo "removed $$w"; done; git worktree prune
