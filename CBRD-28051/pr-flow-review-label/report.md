# Report: Distinct `<TICKET>-pr-<N>-review` Herdr Space Labels for PR Reviews

## 1. Design

### Single source of truth
- **`cubrid-worktree` (`cubrid_worktree/naming.py:review_space_label`)** is the canonical label builder for PR review Herdr Spaces:
  - Ticketed PR: `<TICKET>-pr-<N>-review` (e.g. `CBRD-28051-pr-8844-review`)
  - Unticketed PR: `PR-<N>-review` (e.g. `PR-9001-review`)
- Review worktree directory names and Git branch names (`~/gh/cb/CBRD-XXXXX`, `~/gh/cb/CBRD-XXXXX-pr-<N>`, `~/gh/cb/PR-<N>`) remain unchanged.
- Implementation Spaces keep `<TICKET>-pr-<N>` (or `<TICKET>` / `PR-<N>`).
- `choose_review_target` in `cubrid_worktree/naming.py` was also fixed so unticketed PRs preserve `space_label = "PR-<N>-review"` instead of resetting it via `parse_target("PR-<N>")`.
- `cubrid-pr-flow` (`src/cubrid_pr_flow/executors.py:_resolve_review_space_label` and `_ensure_review_worktree`) reads `space_label` from `cubrid-worktree name --pr <N> --json` / `cubrid-worktree review <N> --reuse --no-herdr --json`, normalizes any legacy `<TICKET>-pr-<N>` / `PR-<N>` string to `-review`, and uses the identical `<TICKET>-pr-<N>-review` / `PR-<N>-review` fallback if `cubrid-worktree` is unavailable.

### Legacy compatibility & ownership verification
- **Verification by `cwd` / `cubrid-role=review` (never label alone)**:
  - In `cubrid-pr-flow` (`_find_review_space`, `_workspace_worktree_match`, `validate_review_target`, `cleanup_review_artifacts`):
    - Canonical `-review` Spaces (`<TICKET>-pr-<N>-review` / `PR-<N>-review`) are matched and accepted, while skipping any Space whose pane `cwd`/`foreground_cwd` resolves to a known non-review worktree.
    - Legacy-labelled Spaces (`<TICKET>-pr-<N>` / `PR-<N>`) are matched **only** when `herdr pane list --workspace <ws_id>` reports a `cwd` or `foreground_cwd` inside a `role == "review"` worktree for PR `<N>` (from `cubrid-worktree list --json`).
    - `validate_review_target(..., allow_legacy=...)` refuses unverified legacy labels (`allow_legacy=False`) so a review prompt can never be routed to an implementation Space sharing the base label (such as `w2TN` at `~/gh/cb/CBRD-28051`).
    - On reuse of a verified legacy review Space (after caller-isolation and target validation succeed), `launch_herdr_review` performs a best-effort `herdr workspace rename <ws_id> <canonical_label>` (confirmed supported by `herdr workspace rename --help`). If rename fails, it logs `rename_warning` and continues reusing the Space without creating a duplicate.
    - `cleanup_review_artifacts` closes canonical `-review` Spaces (skipping any whose pane `cwd` points to a non-review worktree) and closes legacy-labelled Spaces **only** when their pane `cwd` matches a `role == "review"` worktree for PR `<N>`.
  - In `cubrid-worktree` (`cubrid_worktree/herdr.py:open_review_in_herdr`):
    - Checks for an existing canonical `-review` Space first; otherwise searches legacy `<TICKET>-pr-<N>` / `PR-<N>` Spaces only when `_find_matching_pane(ws_id, target_path)` confirms the workspace pane `cwd` is `target_path`, best-effort renames it to `-review`, and reuses it without duplicating.
- **`cubrid-pr-patrol` exclusion** (`my-cubrid-skills/cubrid-pr-patrol/scripts/patrol_state.py`):
  - Added `is_review_space_label` matching `(?i)(?:^|[-_])review(?:$|[-_])` and filtered matching Spaces out of `match_workspace` candidates up front so `exact_label`, `pr_number_in_label`, `ticket_label`, and `ticket_cwd` never pick a review Space as an implementation Space.

---

## 2. Files Changed, Commit SHAs, and Push Results

All three repositories are Tier 1 personal repositories, updated in sibling task worktrees on `feat/review-space-label`, fast-forward merged into `main`, pushed to `origin main`, and cleaned up.

### 1. `/home/vimkim/gh/cubrid-worktree`
- **Commit SHA (`main`)**: `d767419a5691698f5317f5b280acdd1ee27ec064` (`7ee619b..d767419`)
- **Push**: `git -C /home/vimkim/gh/cubrid-worktree push origin main` -> succeeded (`main -> main`)
- **Files changed**:
  - `cubrid_worktree/naming.py`
  - `cubrid_worktree/herdr.py`
  - `README.md`
  - `skills/cubrid-worktree/SKILL.md`
  - `tests/test_naming.py`
  - `tests/test_review.py`
  - `tests/test_herdr.py`

### 2. `/home/vimkim/gh/cubrid-pr-flow`
- **Commit SHA (`main`)**: `bee38d2599d7c6fd33f1e7a8980c1b40934dfc0e` (`710a003..bee38d2`)
- **Push**: `git -C /home/vimkim/gh/cubrid-pr-flow push origin main` -> succeeded (`main -> main`)
- **Files changed**:
  - `src/cubrid_pr_flow/executors.py`
  - `src/cubrid_pr_flow/cli.py`
  - `README.md`
  - `tests/test_pr_flow.py`

### 3. `/home/vimkim/gh/my-cubrid-skills`
- **Commit SHA (`main`)**: `cf7a4445bf3b2e001af01e9918560c7d533e835c` (`c14cf3a..cf7a444`)
- **Push**: `git -C /home/vimkim/gh/my-cubrid-skills push origin main` -> succeeded (`main -> main`)
- **Files changed**:
  - `cubrid-pr-patrol/scripts/patrol_state.py`
  - `cubrid-pr-patrol/SKILL.md`
  - `cubrid-pr-patrol/tests/test_patrol_state.py`

---

## 3. Test & Verification Commands, Exit Codes, and Logs

All checks ran from the merged `main` primary checkouts after the final commits:

| Repository | Command | Result | Exit Code | Saved Log |
| --- | --- | --- | --- | --- |
| `cubrid-worktree` | `cd /home/vimkim/gh/cubrid-worktree && just check` | 48 tests OK + CLI `--help` | `0` | `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/pr-flow-review-label/cubrid-worktree-check.log` |
| `cubrid-pr-flow` | `cd /home/vimkim/gh/cubrid-pr-flow && just check` | 75 tests OK + CLI `--help`/`--version` | `0` | `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/pr-flow-review-label/cubrid-pr-flow-check.log` |
| `my-cubrid-skills` (`cubrid-pr-patrol`) | `cd /home/vimkim/gh/my-cubrid-skills && python3 -m unittest discover -s cubrid-pr-patrol/tests -v` | 7 tests OK | `0` | `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/pr-flow-review-label/cubrid-pr-patrol-check.log` |

Syntax checks (`python3 -m py_compile`) on all modified Python modules also passed with exit code `0` prior to commit, and `cubrid-worktree name --pr 8844 --title "[CBRD-28051] test" --json` after reinstall returned `"name": "CBRD-28051-pr-8844"` and `"space_label": "CBRD-28051-pr-8844-review"`.

---

## 4. Deploy Status

- **`cubrid-worktree`**: Reinstalled via `cd /home/vimkim/gh/cubrid-worktree && just sync` (installed `/home/vimkim/.local/bin/cubrid-worktree` and synced `/home/vimkim/.agents/skills/cubrid-worktree`). Verified `cubrid-worktree name --pr 8844 --title "[CBRD-28051] test" --json` returns `"space_label": "CBRD-28051-pr-8844-review"`.
- **`my-cubrid-skills`**: Synced via `cd /home/vimkim/gh/my-cubrid-skills && just sync && just list` (`update: cubrid-pr-patrol`).
- **`cubrid-pr-flow`**: Inspected live state prior to deploy:
  - `flow.sqlite3` had PR #8844 at `review_state = 'failed'` (with pending `ACT-20`/`ACT-21` `fix_in_herdr` waiting for confirmation, not `review_state = 'running'`) and PR #8632 at `review_state = 'passed'`, `analyze_state = 'running'` (no child process running).
  - `systemctl --user status cubrid-pr-flow.service` showed `Tasks: 1` (idle `serve --interval 15` loop only, no child `_run-review`/`_run-analyze`/`ai-round` workers).
  - Safely stopped, reinstalled, and restarted via `cd /home/vimkim/gh/cubrid-pr-flow && just down && just sync && just up`. Verified `systemctl --user is-active cubrid-pr-flow.service` -> `active` and `cubrid-pr-flow status` succeeded.
- No live Herdr Spaces (`w2X4`, `w2X8`, etc.) were renamed or closed by hand.

---

## 5. Remaining Places Using the Old Convention

1. **Out-of-scope documentation**:
   - `/home/vimkim/gh/my-cubrid-workflow/rules/pr-draft-and-orchestration.md` (line 24) still refers to closing the `PR-<N>` review Space.
2. **PR hint extraction in `herdr-commander`**:
   - `/home/vimkim/gh/herdr-commander/src/herdr_commander/auto_store.py` (`extract_pr_hint`, `binding_key_for_space`) extracts `pr:<N>` from both `<TICKET>-pr-<N>` and `<TICKET>-pr-<N>-review` (because `_PR_HINT_RE` matches `pr-<N>`). No code changes were needed there for this task, though note that an implementation Space and a review Space for the same PR share `pr:<N>` binding key if both are active simultaneously.
3. **Existing live legacy-labelled review Spaces (untouched by hand)**:
   - `w2X4`: label `CBRD-28051-pr-8844`, cwd `/home/vimkim/gh/cb/CBRD-28051-pr-8844` (alongside implementation Space `w2TN` at `/home/vimkim/gh/cb/CBRD-28051`).
   - `w2X8`: label `CBRD-28550-pr-8889`, cwd `/home/vimkim/gh/cb/CBRD-28550-pr-8889` (alongside implementation Space `w2VR` at `/home/vimkim/gh/cb/CBRD-28550`).
   - Both will be automatically verified by `cwd` and renamed to `...-review` on their next `cubrid-pr-flow` review reuse (or closed safely on `cleanup_review_artifacts`).

---

## 요약

`cubrid-worktree`의 `review_space_label`을 단일 소스로 삼아 리뷰 Space 라벨을 `<TICKET>-pr-<N>-review`(`PR-<N>-review`)로 분리하고, `cubrid-pr-flow`는 `cwd`/`cubrid-role=review` 검증을 통과한 기존 레거시 리뷰 Space만 재사용 시 자동 rename하며 `cubrid-pr-patrol`은 `-review` Space를 매칭에서 제외하도록 수정했습니다.
세 Tier 1 저장소(`cubrid-worktree`, `cubrid-pr-flow`, `my-cubrid-skills`)의 전체 테스트(각 48, 75, 7건)를 통과한 뒤 `main`에 fast-forward 병합·푸시하고, `cubrid-worktree` 재설치 및 스킬 동기화를 완료했습니다.
`cubrid-pr-flow.service`는 실행 중인 리뷰 워커가 없음(`Tasks: 1`, `review_state != 'running'`)을 확인한 뒤 안전하게 `just down && just sync && just up`으로 재배포했으며, 기존 `w2X4`/`w2X8` 라이브 Space는 수동 변경 없이 보존했습니다.
