.PHONY: test lint run stats guard-test demo-guard clean-worktrees spec-from-issue review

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

# Gate 4, locally: a fresh Claude Code session reviews a branch against main. It never wrote the code.
review:
	@test -n "$(BRANCH)" || (echo "usage: make review BRANCH=factory/002-request-id" && exit 1)
	git diff main...$(BRANCH) | claude -p "You are a strict reviewer. stdin is the diff of $(BRANCH) against main; specs are in specs/. \
	Review the tests first: do they cover every acceptance item, and were any weakened? Then the code: bugs, security, \
	anything out of scope. Answer in at most 10 short bullet points." --max-turns 8 --allowedTools "Read" "Grep" "Glob"

# Remove the ../wt-* worktrees factory.sh created (branches are kept).
clean-worktrees:
	@for w in ../wt-*; do [ -d "$$w" ] && git worktree remove --force "$$w" && echo "removed $$w"; done; git worktree prune
