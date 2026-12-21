#!/usr/bin/env bash
# Claude Code PostToolUse hook: one JSON line per tool call, summarised by `make stats`.
log_dir=${FACTORY_LOG_DIR:-${CLAUDE_PROJECT_DIR:-.}/logs}
mkdir -p "$log_dir"
jq -c '{ts: (now | todate), event: "tool", session: .session_id, tool: .tool_name}' >>"$log_dir/tool-calls.jsonl"
exit 0
