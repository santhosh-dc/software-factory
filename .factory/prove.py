"""make prove WT=../wt-002-request-id [REVIEW=0]
Writes PROOF.md in the worktree: the evidence a human reads instead of the whole diff, plus a risk-based route.
Exit 0 only if every check and every reviewer passes."""
import hashlib
import json
import pathlib
import re
import subprocess
import sys
import tempfile

from reviewer import review

wt = pathlib.Path(sys.argv[1]).resolve()
with_review = "--no-review" not in sys.argv
root = pathlib.Path(__file__).resolve().parent.parent
py = str(wt / ".venv/bin/python")


def run(*cmd, cwd=wt):
    return subprocess.run(cmd, check=False, cwd=cwd, capture_output=True, text=True)


def last_line(p):
    lines = (p.stdout + p.stderr).strip().splitlines()
    return lines[-1] if lines else ""


branch = run("git", "branch", "--show-current").stdout.strip()
spec_id = branch.removeprefix("factory/")
spec_path = root / "specs" / f"{spec_id}.md"
spec = spec_path.read_text() if spec_path.exists() else ""
run("git", "add", "-A", "-N")  # include new files in the diff
diff = run("git", "diff", "HEAD").stdout
files = run("git", "diff", "HEAD", "--name-only").stdout.split()

checks = []  # (name, ok, detail)
checks.append(("Spec found", bool(spec), f"specs/{spec_id}.md"))
touched_tests = [f for f in files if f.startswith("tests/")]
checks.append(("Approved tests untouched", not touched_tests, ", ".join(touched_tests) or "tests/ not in the diff"))

with tempfile.TemporaryDirectory() as tmp:  # the code as it was when the tests were approved
    subprocess.run(f"git -C '{wt}' archive HEAD | tar -x -C '{tmp}'", shell=True, check=True)
    before = run(py, "-m", "pytest", "-q", "-p", "no:cacheprovider", cwd=tmp)
after = run(py, "-m", "pytest", "-q", "-p", "no:cacheprovider")
checks.append(("Red before the change", before.returncode != 0, last_line(before)))
checks.append(("Green after the change", after.returncode == 0, last_line(after)))
lint = run(str(wt / ".venv/bin/ruff"), "check", ".")
checks.append(("Lint clean", lint.returncode == 0, last_line(lint)))

events = [json.loads(x) for x in (root / "logs/tool-calls.jsonl").read_text().splitlines()] \
    if (root / "logs/tool-calls.jsonl").exists() else []
blocked = [e for e in events if e["event"] == "blocked"]
worker = json.loads((root / f"logs/{spec_id}.json").read_text()) if (root / f"logs/{spec_id}.json").exists() else {}


def tier(path):  # ponytail: path rules; add owners/labels when the repo grows
    if re.match(r"(\.github/|migrations/)|.*auth", path):
        return 3
    if path in ("pyproject.toml", "uv.lock"):
        return 2
    return 1 if path.startswith("app/") else 0


risk = max(map(tier, files), default=0)
# Spec conformance from a different model family; integrity from a fresh Claude session.
reviews = {r: review(diff, spec, r, cwd=str(wt), model=m) for r, m in (("spec", "grok"), ("integrity", "claude"))} \
    if with_review else {}

ok = all(c[1] for c in checks) and all(v["verdict"] == "pass" for v in reviews.values())
if not ok:
    route = "BACK TO THE LINE: fix the failures or answer the findings"
elif risk == 0:
    route = "AUTO-MERGE ELIGIBLE (tier 0): a merge policy may merge it; sampled human audit later"
elif risk == 1:
    route = "HUMAN SKIM: read this proof, then merge; sampled human audit later"
elif risk == 2:
    route = "HUMAN: review this proof and a diff summary"
else:
    route = "HUMAN: line-by-line review plus a second approver"

tests_hash = hashlib.sha256("".join(sorted(
    p.read_text() for p in (wt / "tests").rglob("*.py"))).encode()).hexdigest()[:12]
lines = [
    f"# PROOF · {branch}",
    (f"Spec: specs/{spec_id}.md · base commit {run('git', 'rev-parse', '--short', 'HEAD').stdout.strip()} "
     f"· tests sha256 {tests_hash}"),
    "",
    f"**Route: {route}**",
    f"Risk tier: {risk} (0 docs/tests · 1 app code · 2 dependencies · 3 auth, migrations, CI)",
    f"Files: {', '.join(files)}",
    "",
    "| Check | Result | Detail |",
    "|---|---|---|",
    *[f"| {n} | {'PASS' if k else 'FAIL'} | {d} |" for n, k, d in checks],
]
for name, v in reviews.items():
    lines += ["", f"## Reviewer: {name} · {v.get('model', '?')} · {v['verdict'].upper()}"]
    lines += [f"- {f.get('severity', '?')}: {f.get('issue', '')}" for f in v.get("findings", [])] or ["- no findings"]
if not with_review:
    lines += ["", "## Reviewers: skipped (REVIEW=0)"]
lines += [
    "",
    "## Line stats",
    (f"- Worker: {worker.get('num_turns', '?')} turns, est ${worker.get('total_cost_usd', 0):.2f}; "
     f"reviewers est ${sum(v.get('cost_usd', 0) for v in reviews.values()):.2f}"),
    f"- Guard blocks this session: {len(blocked)}",
]
(wt / "PROOF.md").write_text("\n".join(lines) + "\n")
print("\n".join(lines))
sys.exit(0 if ok else 1)
