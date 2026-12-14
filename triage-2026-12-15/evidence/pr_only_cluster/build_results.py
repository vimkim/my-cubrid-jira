#!/usr/bin/env python3
"""Build 2026-12-15 triage results for the analyze queue (all PR-only re-failures)."""
import json
import os
import subprocess
import sys
from collections import Counter, defaultdict

SWEEP = sys.argv[1]
TMP = os.path.dirname(os.path.abspath(__file__))
PREV_RESULTS = os.path.join(os.path.dirname(SWEEP), "triage-2026-12-14", "results")

queue = json.load(open(os.path.join(TMP, "queue.json")))
fails = json.load(open(os.path.join(TMP, "fails_wide.json")))["items"]

run_fail_count = Counter()
seen = set()
for x in fails:
    k = (x["run_id"], x["testcase"]["path"])
    if k not in seen:
        seen.add(k)
        run_fail_count[x["run_id"]] += 1

RUNS = {
    49206629703: ("stale", "PR #8926 run 49206629703 (TC 86c07eedb8, bfe6a0dcd 없음)"),
    49237950110: ("stale", "PR #9017 run 49237950110 (TC fd0bfc9533, bfe6a0dcd 없음)"),
    49225823403: ("pr_engine", "PR #9161 run 49225823403 (develop에 없는 PR 엔진 ccf589f081, TC는 bfe6a0dcd 포함, 같은 run에서 sql TC {n}개 실패)"),
    49216505535: ("pr_engine", "PR #9179 run 49216505535 sql/03 (develop에 없는 PR 엔진 bf875ce2e3에서 sql/_13_issues/_26_2h의 cbrd_28247_derived_table.sql부터 cbrd_28393.sql까지 15개가 연속 실패; 같은 TC 커밋 d9ebe4ae89로 이전 PR 엔진 cfabb4b68d를 돌린 run 48734396557은 통과)"),
    49241771025: ("pr_engine", "PR #9134 run 49241771025 sql/03 (develop에 없는 PR 엔진 a52828ae8f, TC는 bfe6a0dcd 포함, 같은 shard에서 11개 실패)"),
}

prev_ids = {}
for fn in os.listdir(PREV_RESULTS):
    r = json.load(open(os.path.join(PREV_RESULTS, fn)))
    prev_ids[r["path"]] = r["id"]


def make_id(path):
    if path in prev_ids:
        return prev_ids[path]
    parts = path.split("/")
    base = os.path.splitext(parts[-1])[0]
    if len(base) >= 6 and not base.isdigit():
        return base
    parent = parts[-3] if parts[-2] == "cases" else parts[-2]
    return f"{parent}-{base}"


def history_since(path, since):
    out = subprocess.run(
        ["cubrid-tcc", "--json", "history", path, "--suite", "sql", "--since", since],
        capture_output=True, text=True, check=True).stdout
    return json.loads(out).get("occurrences", [])


by_path = defaultdict(list)
for x in fails:
    by_path[x["testcase"]["path"]].append(x)

rows = []
used_ids = set()
for it in queue["items"]:
    path = it["path"]
    tid = make_id(path)
    assert tid not in used_ids, tid
    used_ids.add(tid)
    note_at = it["notes"][0]["created_at"]
    after = sorted({x["run_id"] for x in by_path[path] if x["completed_at"] > note_at})
    unknown = [r for r in after if r not in RUNS]
    if unknown:
        raise SystemExit(f"{path}: unexpected run(s) {unknown}")
    occ = [o for o in history_since(path, "2026-12-03T00:00:00Z") if (o.get("completed_at") or "") > note_at]
    fail_n = sum(1 for o in occ if o["outcome"] == "FAIL")
    pass_n = sum(1 for o in occ if o["outcome"] == "PASS")
    dev_pass = sum(1 for o in occ if o["outcome"] == "PASS" and (o.get("testcase_branch") or "") == "develop")
    dev_fail = sum(1 for o in occ if o["outcome"] == "FAIL" and (o.get("testcase_branch") or "") == "develop")
    assert dev_fail == 0, (path, dev_fail)
    kinds = {RUNS[r][0] for r in after}
    descs = [RUNS[r][1].format(n=run_fail_count[r]) for r in after]
    actions = []
    if "stale" in kinds:
        actions.append("bfe6a0dcd가 없는 PR은 tc/pr-N 브랜치를 최신 cubrid-testcases develop 위로 rebase(또는 develop merge)한다")
    if "pr_engine" in kinds:
        actions.append("PR 엔진에서만 난 실패는 해당 PR 작성자가 자기 변경의 영향인지 확인한다")
    note_day = note_at[:10]
    body = (
        f"CBRD-28582 triage 2026-12-15: 신규 JIRA 이슈 없음. flaky가 아니다. "
        f"{note_day} 노트 이후 실패 {fail_n}회는 모두 develop과 무관한 PR 고유 실패다: "
        + "; ".join(descs)
        + f". 같은 기간 develop 브랜치 실행은 통과 {dev_pass}회, 실패 0회다(전체 통과 {pass_n}회). "
        + "조치: " + ", ".join(actions) + "."
    )
    ref = f"run:{after[-1]}"
    cmd = (f"cubrid-tcr note {path} --suite sql --reason collateral --ref {ref} "
           f"--body {json.dumps(body, ensure_ascii=False)}")
    result = {
        "id": tid, "suite": "sql", "bucket": it["bucket"], "triage_stage": it["triage_stage"],
        "path": path, "verdict": "pr_caused", "origin_issue": None, "summary": "",
        "draft_file": None, "comment_file": None, "existing_issue": None,
        "failure_signature": "Re-failed only in PR-only runs after the last collateral note: stale tc/pr-N branches lacking bfe6a0dcd (#8926, #9017) or unmerged PR engines (#9161, #9179, #9134)",
        "relates_with": ["pr_only_cluster"], "dup_candidates": [],
        "proposed_commands": [cmd],
        "evidence": [os.path.join(SWEEP, "evidence/pr_only_cluster/README.md"),
                     os.path.join(SWEEP, "evidence/pr_only_cluster/cluster-table.tsv")],
        "notes": f"Since {note_at}: {fail_n} FAIL in runs {after}, {pass_n} PASS ({dev_pass} on develop TC branch, 0 develop FAIL).",
        "tcr": {"case": path, "suite": "sql", "reason": "collateral", "ref": ref, "body": body},
        "gate": {"dup_clear": True, "checks_clean": True, "dry_run_ok": None, "evidence_runs": len(after)},
    }
    with open(os.path.join(SWEEP, "results", f"{tid}.json"), "w") as f:
        json.dump(result, f, ensure_ascii=False, indent=2)
        f.write("\n")
    rows.append((tid, path, note_at, fail_n, ",".join(map(str, after)), pass_n, dev_pass, "+".join(sorted(kinds)), ref))

with open(os.path.join(SWEEP, "evidence/pr_only_cluster/cluster-table.tsv"), "w") as f:
    f.write("id\tpath\tlast_note_at\tfails_since_note\tfail_runs\tpasses_since_note\tdevelop_passes\tkind\tref_run\n")
    for r in rows:
        f.write("\t".join(map(str, r)) + "\n")
print(len(rows), Counter(r[7] for r in rows))
