# [Survey] OpenCode Go ($10/월) + omp/opencode 하네스 분리 및 자동화 실효성 평가

**한 줄 요약**: 상위 EPIC [CBRD-29207](https://jira.cubrid.org/browse/CBRD-29207)의 1차 실험으로, OpenCode Go($10/월) 정액 구독과 `omp`·`opencode` 하네스를 결합해 공개 CUBRID PR 리뷰·이슈 재현·레포 위생 3개 트랙의 결함 탐지력과 쿼터 효율을 실측한 결과 보고다.

## Issue Triage

**이슈 수행 목적**: OpenCode Go 정액 구독에서 어떤 모델·하네스 조합이 CUBRID `C/C++` 코드 리뷰 및 개발 자동화 오프로드 계층으로 실제 쓸 만한지 정량·정성 근거로 검증한다.

**이슈 수행 이유**: Greptile 크레딧 비용(`$1+/PR`)과 Claude Code 상위 플랜 한도 부담을 낮추면서 PR 사전 점검, 에러 로그 재현, 문서-코드 위생 점검을 돌릴 수 있는 저비용 대안의 실전 한계와 적정 설정을 확인해야 한다.

**영향**: `go-glm-fast` (`glm-5.3-flash`)와 `go-qwen-fast` (`qwen3.8-flash`)가 공개 CUBRID PR에서 실제 사람·Greptile 핵심 지적과 후속 커밋 수정 사항을 포착했고, 전체 실험 후에도 월간 쿼터의 6%만 소모해 저비용 오프로드 계층 도입 타당성을 확보했다.

**이슈 수행 방안**: 본 Sub-task의 모델 순위·경제성·Track 2/3 결론은 유효하므로 전면 재측정 없이 유지하고, 4-1절의 초기 `opencode` 타임아웃 건은 [CBRD-29210](https://jira.cubrid.org/browse/CBRD-29210)에서 교정 완료했으며, 최종 표준 하네스(`pi` + `glm-5.3-flash`) 및 CTO ROI 평가는 [CBRD-29225](https://jira.cubrid.org/browse/CBRD-29225)를 따른다.

---

## Description

### 핵심 결론 요약 (TL;DR)

- **최근 오픈·가성비 AI 모델의 성능 도약**: `glm-5.3-flash`, `qwen3.8-flash` 등 저비용 모델의 코드 분석 및 도구 활용 능력이 크게 올라와, **월 $10 정액 구독(OpenCode Go) + `omp` 하네스 조합만으로 CUBRID `C/C++` 코드 리뷰와 반복 개발 자동화에서 저비용·고효율**을 낼 수 있음을 실측으로 확인했다.
- **실측 달성 성과**: 공개 CUBRID PR 5건 중 3건에서 실제 결함·후속 수정 사항을 포착(PR #9217 Greptile·사람 핵심 지적 `query_executor.c:14486` 일치, PR #9171 후속 커밋 2건 + `-z ','` 버그, PR #9208 UAF/mutex 누수)했고, Track 2(이슈 자동 재현, 100초)·Track 3(안전 위생 패치 + 테스트 통과, 115초)을 모두 완주했다.
- **압도적 경제성 (오프로드 계층)**: 전체 20여 회 실험 후에도 **월간 구독 쿼터의 6%만 소모(잔여 94%)**했고 Flash/Qwen 배치 기준 실효 원가는 약 `$0.01~0.03/건`이다. Greptile(`$1+/PR`)과 Claude CLI(Max `$100` / Ultra `$200`)를 대체하기보다 **PR 사전 점검·반복 배치 오프로드 계층**으로 병행할 때 고가 쿼터 절감 효과가 가장 크다.
- **최적 조합 및 튜닝**: 기본·자동화는 `go-glm-fast`, 심층 추적은 `go-qwen-fast`가 유리하며, `omp` 하드 턴 상한(`--max-turns`)과 `thinking` 조정으로 PR #9208을 541초 타임아웃에서 171초 완주로 개선했다(`deepseek-v4-pro`는 과탐색 및 약 21배 쿼터 소모로 비추천).

### 후속 검증·교정 및 재측정 판단 (2026-12-22)

- **전면 재측정은 불필요하다**: 본 이슈의 핵심 결론(모델 순위 `go-glm-fast` > `go-qwen-fast` >> `deepseek-v4-pro`/`v4.1-flash`, 월 $10 구독 경제성, Track 2·3 실효성, `omp` 턴 상한 튜닝)은 동일 `omp` 환경 실측이므로 그대로 유효하다.
- **4-1절 `opencode` 비교 교정 완료 ([CBRD-29210](https://jira.cubrid.org/browse/CBRD-29210))**: 4-1절에서 `opencode`가 PR #9217에서 570.1초 타임아웃됐던 원인은 하네스 결함이 아니라 `oh-my-opencode` 플러그인(+18.7K 토큰) 미격리와 프로바이더 라우팅 오류였으며, Clean 격리 후 재측정에서는 187.13초 만에 완주했다.
- **4-하네스 확장 및 최종 표준 ([CBRD-29225](https://jira.cubrid.org/browse/CBRD-29225))**: 후속 4-하네스(`codex`·`pi`·`omp`·`opencode`) 및 Claude 5.5·Greptile 비교 결과, 실무 표준 하네스는 `omp`보다 가볍고 빠른 `pi`(`1.11.0`)로 갱신됐다. 상세 판단은 [opencode-go-harness-candidates.md](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/opencode-go-harness-candidates.md)에 정리했다.

### 전체 보고서 및 차트
- 상세 표, 3종 시각화 차트, PR별 비교 근거는 [my-cubrid-docs 보고서](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/opencode-go-experiment-report.md)에 정리했다.

### 실험 구성
- **상위 EPIC**: [CBRD-29207](https://jira.cubrid.org/browse/CBRD-29207)
- **구독 / 하네스**: OpenCode Go ($10/월 정액) + `omp` (v19.7.0) / `opencode` (v2.5.1)
- **대상 트랙 (공개 `CUBRID/cubrid` PR 및 개인 실험 레포 한정, `GH_TOKEN` 제거 · worktree 격리)**:
  - **Track 1**: `CUBRID/cubrid` 공개 PR 5건([#9171](https://github.com/CUBRID/cubrid/pull/9171), [#9181](https://github.com/CUBRID/cubrid/pull/9181), [#9208](https://github.com/CUBRID/cubrid/pull/9208), [#9210](https://github.com/CUBRID/cubrid/pull/9210), [#9217](https://github.com/CUBRID/cubrid/pull/9217)) 리뷰 벤치마크 16건 + `opencode` 공정 비교 2건 + `omp` 튜닝 A/B 3건
  - **Track 2**: 에러/버그 리포트 기반 최소 재현 스크립트 작성 및 실행 검증 (`go-glm-fast`)
  - **Track 3**: 개인 저장소 문서-코드 드리프트 자동 패치 및 문법/테스트 검증 (`go-glm-fast`)

### 핵심 실측 결과

![전체 실험 달성 성과 요약 (Track 1·2·3)](01-achievement-scorecard.png){width=800}

1. **Track 1 (PR 리뷰 적중 성과)**
   - `go-glm-fast` (`glm-5.3-flash`): **PR #9217**(`296.0s`)에서 Greptile과 사람 리뷰어가 함께 지적한 `src/query/query_executor.c:14486` (`qexec_nl_batch_reset()`의 stale `batch->saved` 메모리 잔존) 결함을 파일·라인까지 정확히 일치시켰고, **PR #9171**(`115.5s`)에서도 후속 커밋에 반영된 `lockfree_transaction_reclaimable.hpp:98` 주석 불일치를 포착했다.
   - `go-qwen-fast` (`qwen3.8-flash`): 느리지만(`476.5~485.4s`) **PR #9171** 후속 커밋 2건(`docs/build.md:14`, `lockfree_transaction_reclaimable.hpp:98`) + dead code를 사전 포착했고, **PR #9208**에서도 `query_manager.c:714` UAF 위험과 인접 함수 mutex 미해제 반환을 짚었다.
   - `go-two-stage` (`glm-5.3-flash` -> `kimi-k3.1-pro`): PR #9171(3건->0건), #9181(1건->0건)에서 Stage 2가 오탐 후보를 반증 제거했다(단 #9208은 Stage 2 스키마 검증 `exit 4` 발생).
   - `go-deepseek-pro` / `deepseek-v4.1-flash`: 30~53턴 과탐색으로 540초 타임아웃이 반복되었고, `pro`는 건당 5시간 쿼터를 6~8% 소모(Flash 대비 약 21배)해 비효율적이었다. (`deepseek-v4-pro`는 OpenCode 워크스페이스의 중국 호스팅 허용 설정이 추가로 필요했다.)

2. **Track 2 · Track 3 (실행 검증 및 안전 패치)**
   - Track 2 (`100.6s`, 환산 `$0.0120`): 파서 버그 원인(`score_reviews.py`) 특정 후 임시 재현 스크립트를 실행해 `reproduced: true` (`exit=42`)와 수정 방향을 도출했다.
   - Track 3 (`114.8s`, 환산 `$0.0217`): 문서 누락(`lsp` 툴)만 안전 패치(`janitor.patch`)로 생성하고 `py_compile` + `--self-test` 통과를 확인했으며, 인터페이스 변경 성격의 2건은 `proposed_only`로 분리 보고했다.

3. **`omp` vs `opencode` 공정 비교 및 `omp` 튜닝 A/B**
   - 동일 `go-glm-fast` 비교에서 `opencode`는 PR #9171(`363.0s`)에서 `shell`로 `-z ','` 검증 스크립트를 돌려 Greptile 결함을 적중했으나, `oh-my-opencode` 플러그인 등으로 첫 턴 입력이 26K~31K 토큰(`omp` 약 5K)으로 커져 PR #9217(`570.1s`)에서는 타임아웃되었다.
   - `omp`에 하드 턴 상한 확장(`omp_turn_budget.ts`, `--max-turns 12`) + `--thinking low`를 적용한 A/B 테스트에서 **PR #9208이 `541.6s` 타임아웃에서 `171.3s` 완주로 전환**되었다. 단, 300s 제한 + 12턴에서는 13턴 `yield` 합성 중 마감 초과가 발생해(`#9210`), `--timeout 420~540`에 `--max-turns 8~10`이 적정선으로 확인되었다.

4. **구독 쿼터 및 경제성**
   - 전체 실험 완료 후 `omp usage` 기준 **5시간 `32.0%` · 주간 `12.0%` · 월간 `6.0%`**만 소모했다(Flash/Qwen/2-Stage 12건 배치는 월간 `1.0%p` 소모).
   - 공개 요금 기준 실효 건당 원가가 약 `$0.01~0.03` 수준이므로 Greptile(`$1+/PR`)·Claude CLI(Max `$100` / Ultra `$200`)를 대체하기보다 **반복 배치 및 PR 사전 점검 오프로드 계층**으로 활용하는 것이 가장 경제적이다.

![OpenCode Go 누적 쿼터 소모 및 모델별 효율 비교](02-quota-burn.png){width=800}

![기존 도구 대비 비용 및 역할 계층 비교](03-cost-comparison.png){width=800}
