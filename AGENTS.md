# AGENTS.md

Tiny URL-shortener API used to demo a software factory. Read this before every task.

## Commands
- Install: `uv sync`
- Test: `make test`
- Lint: `make lint`
- Run: `make run` (http://127.0.0.1:8000/docs)

## Layout
- `app/main.py`: the FastAPI app
- `tests/`: pytest; `tests/conftest.py` gives a `client` fixture
- `specs/`: work orders, one per task (`specs/TEMPLATE.md`)

## Rules
- Work only on the spec you were given. Ideas that are out of scope go in HANDOFF.md under "Ideas".
- Tests are the contract. In the build phase `tests/` is locked: make the code pass the tests.
  Never edit, skip or delete a test to get green.
- Standard library first. No new dependencies without asking.
- Done = `make lint && make test` pass.

## Stop the line
If any of these happen, stop. Write QUESTIONS.md with what you tried and what you need, then end your turn:
- the spec is unclear or conflicts with the code
- the change touches `.github/`, `migrations/` or anything auth-related
- a test looks wrong (do not change it; explain why)
- the same error survives two fix attempts

## Before you stop
Update HANDOFF.md (copy `HANDOFF.template.md`): what is done, what is next, open questions, how to verify.
