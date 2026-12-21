"""`make stats`: what the line did. Reads logs/*.json (factory.sh workers) and logs/tool-calls.jsonl (hooks)."""
import collections
import json
import pathlib

logs = pathlib.Path("logs")

print("Workers (from claude -p --output-format json)")
print(f"{'spec':28} {'ok':>3} {'turns':>6} {'min':>5} {'in tok':>9} {'out tok':>8} {'est $':>7}")
for f in sorted(logs.glob("*.json")):
    try:
        r = json.loads(f.read_text())
    except json.JSONDecodeError:
        print(f"{f.stem:28} still running or crashed (see {f.stem}.err)")
        continue
    u = r.get("usage", {})
    tokens_in = u.get("input_tokens", 0) + u.get("cache_read_input_tokens", 0) + u.get("cache_creation_input_tokens", 0)
    print(f"{f.stem:28} {'no' if r.get('is_error') else 'yes':>3} {r.get('num_turns', 0):>6} "
          f"{r.get('duration_ms', 0) / 60000:>5.1f} {tokens_in:>9} {u.get('output_tokens', 0):>8} "
          f"{r.get('total_cost_usd', 0):>7.2f}")

events = [json.loads(line) for p in logs.glob("tool-calls.jsonl") for line in p.read_text().splitlines() if line]
tools = collections.Counter(e["tool"] for e in events if e["event"] == "tool")
blocked = [e for e in events if e["event"] == "blocked"]
print("\nTool calls:", ", ".join(f"{t} {n}" for t, n in tools.most_common()) or "none yet")
print(f"Blocked by guard: {len(blocked)}")
for e in blocked[-5:]:
    print(f"  {e['ts']}  {e['why']}")
# ponytail: est $ is what the API would charge; on a subscription it shows how fast you burn your limit.
