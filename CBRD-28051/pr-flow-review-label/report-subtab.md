# 1 CBRD = 1 Space Lead + Review Sub-Tab (`A+idle`) Report

## 1. Design Summary (Option A + Idle Space Lead FYI Notice)

To satisfy **1 CBRD = 1 Space (1 Space Lead)** while keeping PR review workers strictly isolated from the implementer's working tree and Tab 1 context:

1. **Priority 1 — Existing Isolated Review Space Reuse**:
   - If an isolated canonical `<TICKET>-pr-<N>-review` / `PR-<N>-review` Space (or a cwd-verified legacy `<TICKET>-pr-<N>` / `PR-<N>` review Space, best-effort renamed to `-review` on reuse) already exists, `cubrid-pr-flow` reuses it via `hss ensure --reuse`.
2. **Priority 2 — Sub-tab `review-pr-<N>` Inside Existing Implementation Space Lead**:
   - After preparing a separate `role=review` worktree (`~/gh/cb/<TICKET>-pr-<N>`), if an implementation Space Lead exists for the ticket/PR (`CBRD-XXXXX-pr-<N>` or `CBRD-XXXXX`), `cubrid-pr-flow` launches or reuses a **non-primary sub-tab `review-pr-<N>`** (`tabs[1..8]`) inside that Space via `hss tab spawn|send --workspace <impl_ws>` (allowing invocation even when Tab 1 triggered `start`), refusing Tab 1 or the caller's own tab/pane.
3. **Priority 3 — Isolated `-review` Space Fallback**:
   - When no implementation Space exists (e.g., third-party PR review) or when the target Space hits `TAB_LIMIT_REACHED`, `SPACE_AGENT_LIMIT_REACHED`, or lacks `--workspace` support on `hss tab`, `cubrid-pr-flow` falls back cleanly to an isolated `<TICKET>-pr-<N>-review` / `PR-<N>-review` Space (`hss ensure --cwd <path> --label <space_label>`).
4. **A+idle — Non-Intrusive Space Lead Notification**:
   - Controlled by `notify_lead_on_review_start` (`CUBRID_PR_FLOW_NOTIFY_LEAD_ON_REVIEW_START`, default `true`).
   - Only when the implementation Space's primary tab (`tabs[0]`) is positively confirmed `idle` or `done` with an active `agent_kind` (never interrupting `working`, `busy_bg`, or `blocked`, and never self-notifying when `caller_ws == impl_ws`), `cubrid-pr-flow` sends a concise single-line `<500 chars` FYI notice via `hss send <impl_ws> --prompt - --json` without `--force`.
   - Best-effort: `AGENT_BUSY` races or transient notification errors never fail the review launch.
5. **Safe Cleanup & Tab 1 Guards**:
   - `herdr-commander` enforces strict 4-tier hierarchy on `hcmd tab --workspace` (`tab_lead`/`pane_worker` refused) plus `CANNOT_TARGET_PRIMARY_TAB` (`tab send --workspace`) and `CANNOT_CLOSE_PRIMARY_TAB` (`tab close`).
   - `cleanup_review_artifacts` closes non-primary `review-pr-<N>` sub-tabs (`closed_tabs`) while preserving `tabs[0]`, unrelated sub-tabs, and the parent implementation Space, and cleans up isolated `-review` Spaces and unlocked `role=review` worktrees.

---

## 2. Changed Repositories & Pushed Commits (`main`)

| Repository | Commit SHA (`main`) | Changed Files | Push / Scope Note |
| :--- | :--- | :--- | :--- |
| `/home/vimkim/gh/herdr-commander` | `52a913205548a12ed26ff2987f95d9e6c6d0dd7b` | `src/herdr_commander/snapshot.py`, `src/herdr_commander/orchestrate.py`, `src/herdr_commander/cli.py`, `tests/test_hierarchy.py` | Pushed `origin/main` (`30abd7b..52a9132`); `feat/review-subtab` worktree/branch removed |
| `/home/vimkim/gh/cubrid-worktree` | `6254f6ecad102561ff3455af1c5d4514699b1fec` | `cubrid_worktree/herdr.py`, `README.md`, `skills/cubrid-worktree/SKILL.md`, `tests/test_herdr.py`, `tests/test_review.py` | Pushed `origin/main` (`d767419..6254f6e`); `feat/review-subtab` worktree/branch removed |
| `/home/vimkim/gh/cubrid-pr-flow` | `3e88069b555d149ac131d292147b16d320710ff4` (Option A) -> `6f2242ca0ec66ed416bf439f51d716dd9c900b9f` (A+idle) | `src/cubrid_pr_flow/db.py`, `src/cubrid_pr_flow/executors.py`, `src/cubrid_pr_flow/orchestrator.py`, `src/cubrid_pr_flow/cli.py`, `README.md`, `tests/test_pr_flow.py` | Pushed `origin/main` (`95e7425..3e88069..6f2242c`); worktrees/branches removed |
| `/home/vimkim/gh/my-cubrid-skills` | No Part 2 changes needed (`cf7a4445bf3b2e001af01e9918560c7d533e835c` from Part 1) | `cubrid-pr-patrol` unchanged | `sub.any_working` and `is_review_space_label` already compatible |

---

## 3. Verification Results & Saved Logs

| Repository | Command | Result | Log Path |
| :--- | :--- | :--- | :--- |
| `herdr-commander` | `cd /home/vimkim/gh/herdr-commander && just check` | **exit 0** — `ruff check .` passed, `ruff format --check .` (33 files) passed, **131 tests OK**, `uv build` succeeded | [herdr-commander-subtab-check.log](file:///home/vimkim/gh/my-cubrid-jira/CBRD-28051/pr-flow-review-label/herdr-commander-subtab-check.log) |
| `cubrid-worktree` | `cd /home/vimkim/gh/cubrid-worktree && just check` | **exit 0** — **49 tests OK**, `--help` passed | [cubrid-worktree-subtab-check.log](file:///home/vimkim/gh/my-cubrid-jira/CBRD-28051/pr-flow-review-label/cubrid-worktree-subtab-check.log) |
| `cubrid-pr-flow` | `cd /home/vimkim/gh/cubrid-pr-flow && just check` | **exit 0** — **89 tests OK** (including `test_70`, `test_71`, `test_72`), `--help` & `--version` passed | [cubrid-pr-flow-subtab-check.log](file:///home/vimkim/gh/my-cubrid-jira/CBRD-28051/pr-flow-review-label/cubrid-pr-flow-subtab-check.log) |

---

## 4. Deployment & Live Smoke Checks

1. **`herdr-commander`**:
   - Verified `herdr-commander-auto.service` (`Tasks: 1`), ran `just daemon::down && just sync && just daemon::up`.
   - `systemctl --user is-active herdr-commander-auto.service` -> `active`.
   - `hcmd tab spawn --help | grep -- --workspace` -> `--workspace WORKSPACE` present.
   - Read-only smoke test: `hcmd tab list --workspace w2TN --json` -> exit `0`, valid JSON (`workspace_id: "w2TN"`, `count: 2`).
2. **`cubrid-worktree`**:
   - Ran `cd /home/vimkim/gh/cubrid-worktree && just sync && cubrid-worktree --help >/dev/null` -> exit `0`.
3. **`cubrid-pr-flow`**:
   - Pre-deploy check confirmed no active `review_state == 'running'` and `cubrid-pr-flow.service` had `Tasks: 1`.
   - Ran `cd /home/vimkim/gh/cubrid-pr-flow && just down && just sync && just up`.
   - `systemctl --user is-active cubrid-pr-flow.service` -> `active`.
   - `cubrid-pr-flow status` -> `review_backend: herdr`, `review_launcher: ai-agent`, `notify_lead_on_review_start: True`.
4. Live Herdr Spaces (`w2TN`, `w2X4`, `w2VR`, `w2X8`, `w2XA`) were left untouched.

---

## 5. 3줄 요약

1. 티켓 구현 Space Lead가 존재할 때 독립 `role=review` 워크트리 기반 `review-pr-<N>` sub-tab을 같은 Space 안에 띄워 `1 CBRD = 1 Space Lead`를 유지하고, 없을 때만 `-review` 독립 Space로 폴백하도록 `herdr-commander`, `cubrid-worktree`, `cubrid-pr-flow`를 구현·검증했습니다.
2. 리뷰가 시작되면 구현 Space Lead(`tabs[0]`)가 `idle`/`done`으로 확인된 경우에만 `--force` 없이 1줄 `[cubrid-pr-flow FYI]` 알림을 보내 `working`/`blocked` 작업은 방해하지 않습니다 (`A+idle`).
3. 세 저장소 모두 `main` 머지·전체 테스트 통과(131/49/89 OK)·`origin main` 푸시 및 안전 재배포를 완료했습니다.
