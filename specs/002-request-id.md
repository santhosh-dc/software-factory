# 002 · Request IDs on every response

## Goal
Every response carries an `X-Request-ID` header so support can trace a request through the logs.

## Context
`app/main.py`. Use a FastAPI/Starlette HTTP middleware. Approved tests: `tests/test_request_id.py`
on branch `factory/002-request-id`.

## Acceptance (each one becomes a test)
- [ ] A request without `X-Request-ID` gets a new one: 32 lowercase hex characters
- [ ] A valid incoming `X-Request-ID` (1–64 chars of letters, digits, `-`) is echoed back unchanged
- [ ] An invalid incoming value (too long or bad characters) is replaced with a new ID

## Out of scope
Logging the ID, propagating it to other services.

## Constraints
No new dependencies. Use `uuid.uuid4().hex`.

## Done when
`make lint && make test` pass; the PR links this spec; HANDOFF.md is updated.
