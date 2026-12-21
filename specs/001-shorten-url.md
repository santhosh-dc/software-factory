# 001 · Shorten a URL

## Goal
Clients can turn a long URL into a short code and follow the code back to the URL.

## Context
`app/main.py` (FastAPI). Store links in memory for now; a dict is fine.

## Acceptance (each one becomes a test)
- [ ] `POST /shorten` with `{"url": "https://example.com/a"}` returns 201 and `{"code": "<6 letters/digits>", "url": "<original>"}`
- [ ] `POST /shorten` with a value that is not an http(s) URL returns 422
- [ ] `GET /{code}` for a known code redirects (307) to the original URL
- [ ] `GET /{code}` for an unknown code returns 404

## Out of scope
Persistence, custom codes, expiry, analytics, auth.

## Constraints
No new dependencies. Codes come from `secrets`, not `random`.

## Done when
`make lint && make test` pass; the PR links this spec; HANDOFF.md is updated.
