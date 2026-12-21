@AGENTS.md

## Claude Code specifics
- `.claude/settings.json` runs `.factory/guard.sh` before tool calls and logs every call to `logs/tool-calls.jsonl`.
  If the guard blocks you, don't look for a workaround: follow "Stop the line".
- Use plan mode for anything that touches more than one file, and wait for approval.
- Use subagents for broad exploration so the main context stays small.
- When the context is getting full, update HANDOFF.md first, then suggest `/clear`.
