# NNN · Short title

## Goal
One or two sentences: the user-visible outcome and why it matters.

## Context
Files and patterns to follow. Anything already available (libraries, services).

## Acceptance (each one becomes a test)
- [ ] Given ..., when ..., then ...
- [ ] ...

## Out of scope
What not to build, so the agent doesn't gold-plate.

## Constraints
Performance, security, dependencies, style. "No new dependencies" is a good default.

## Done when
`make lint && make test` pass; the PR links this spec; HANDOFF.md is updated.
