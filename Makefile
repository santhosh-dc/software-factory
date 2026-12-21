.PHONY: test lint run stats guard-test demo-guard clean-worktrees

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

# Remove the ../wt-* worktrees factory.sh created (branches are kept).
clean-worktrees:
	@for w in ../wt-*; do [ -d "$$w" ] && git worktree remove --force "$$w" && echo "removed $$w"; done; git worktree prune
