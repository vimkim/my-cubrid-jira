# [Survey] 4-하네스(codex/pi/omp/opencode) 성능 매트릭스 · Greptile/Claude 5.5 비교 · JIRA 중복 판별 ROI 평가

**한 줄 요약**: 상위 EPIC [CBRD-29207](https://jira.cubrid.org/browse/CBRD-29207)의 3차 실험으로, `codex`·`pi`·`omp`·`opencode` 4개 하네스 성능 매트릭스를 실측하고 OpenCode Go($10/월)가 Greptile·Claude Code 5.5 수준의 코드 리뷰 및 공개 CBRD JIRA 중복 판별에서 회사 비용 지불 가치가 있는지 CTO 보고 수준으로 정량 평가한 결과다.

## Issue Triage

**이슈 수행 목적**: OpenCode Go($10/월)를 중심으로 4개 오픈소스 하네스의 런타임 효율을 비교하고, Greptile($1+/PR) 및 Claude Code 5.5(Sonnet/Opus) 대비 PR 결함 탐지력·JIRA 중복 판별 가성비·기업 도입 TCO/보안 경계를 실측 근거로 확립한다.

**이슈 수행 이유**: [CBRD-29208](https://jira.cubrid.org/browse/CBRD-29208)과 [CBRD-29210](https://jira.cubrid.org/browse/CBRD-29210)에서 `omp`와 `opencode`를 검증했으나, `codex`·`pi`까지 포함한 하네스 매트릭스와 실제 Claude Code 5.5·Greptile 대비 정밀 결함 재현율, 그리고 단순 반복 작업(JIRA 중복 판별)의 ROI 수치까지 확보해야 조직 단위 도입 여부를 판단할 수 있다.

**영향**: 4-하네스 중 `pi`(`1.11.0`)가 가장 가볍고 빠르며 높은 적중률을 보였고, OpenCode Go는 Greptile을 완전 대체하지는 못하지만 Claude 5.5와 대등/일부 우위 성능을 1/10 비용으로 제공하며 JIRA 중복 판별에서는 `glm-5.3-flash`가 Claude Sonnet 5.5 대비 73배 저렴하면서 F1 우위를 달성해 계층형 오프로드 도입 타당성을 입증했다.

**이슈 수행 방안**: 본 Sub-task의 상세 보고서([harness-matrix-and-greptile-parity.md](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/harness-matrix-and-greptile-parity.md)) 및 CTO 요약서([cto-brief-opencode-go-roi.md](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/cto-brief-opencode-go-roi.md))를 기준으로 표준 오프로드 하네스는 `pi` + `glm-5.3-flash`로 고정하고 공개 저장소·공개 CBRD 트리아지부터 단계적 파일럿을 진행한다.

---

## Description

### 핵심 결론 요약 (CTO 3대 질문 직답)

1. **4-하네스 성능 매트릭스 1위 (`pi 1.11.0`)**: 동일 모델(`glm-5.3-flash`, `thinking=low`, `max_turns=10`)로 공개 `CUBRID/cubrid` PR 5건([#9179](https://github.com/CUBRID/cubrid/pull/9179), [#9181](https://github.com/CUBRID/cubrid/pull/9181), [#9193](https://github.com/CUBRID/cubrid/pull/9193), [#9205](https://github.com/CUBRID/cubrid/pull/9205), [#9217](https://github.com/CUBRID/cubrid/pull/9217))을 측정한 결과 **`pi`가 5/5 완주, 평균 100.3초(중앙 87.2초), 1턴 1,496토큰, 의미 Greptile 적중 3.5/6(`$0.011/PR`)**으로 1위를 기록했다. (`codex`는 OpenCode Go에서 `--output-schema` 적용 시 1턴 도구 미호출 비호환이 확인됐고 `--no-schema` 시 `#9205` 390초 타임아웃 발생)
2. **Q1. Greptile · Claude Code 5.5만큼 버그를 잘 잡는가?**: **단일 패스로 Greptile(6/6)을 100% 대체하지는 못한다.** 그러나 동일 5개 PR의 실제 결함 원인 기준 감사에서 **`Claude Opus 5.5`(`$0.731/PR`)가 1.0/6, `Claude Sonnet 5.5`(`$0.109/PR`)가 0.5/6**에 그친 반면, **`pi + glm-5.3-flash`(`$0.011/PR`)는 3.5/6(3정확+1부분)**, **`pi + Union(glm-5.3-flash + glm-5.4)`(`$0.176/PR`)는 4.5/6(4정확+1부분)**을 포착했다.
3. **Q2. 회사에서 비용 지불 가치가 있는가?**: **고가 도구 "대체"가 아닌 "1인당 월 $10 계층형 오프로드"로 투자 가치가 높다.** 10인 팀 기준 Claude Max($100/인) + Greptile($30/인)에 OpenCode Go 월 $100(연 $1,200)만 추가해 PR 1차 사전 점검·재현·반복 배치를 오프로드하면 Greptile 재리뷰 크레딧 절감 및 Ultra($200) 업그레이드 억제만으로도 손익분기를 넘긴다. 단, 모델 공급사별 데이터 보존 정책(`opencode.ai/docs/go/#privacy`) 확인 전까지는 **공개 저장소와 공개 `jira.cubrid.org` CBRD에만 한정**한다.
4. **Q3. JIRA 중복 이슈 판별 같은 간단 작업에서 가성비가 나오는가?**: **강력 추천 수준이다.** 공개 CBRD 30건(Duplicate 링크 15 + Hard Negative 15) 실측에서 **`glm-5.3-flash`가 정확도 0.733 · F1 0.692 · 텍스트 판별 가능 9/9(100%) · 중앙 2.67초 · 1,000건당 `$0.29`**를 기록해 `claude-sonnet-5-5`(F1 0.609, `$21.09/1k`) 대비 **73배 저렴하면서 F1 우위**를 보였다. (대량 비코딩 배치는 Go 약관 준수를 위해 종량 API `$0.29/1k`로 분리 권장)

### 전체 보고서
- 상세 기술 보고서: [harness-matrix-and-greptile-parity.md](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/harness-matrix-and-greptile-parity.md)
- CTO 보고용 요약서: [cto-brief-opencode-go-roi.md](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/cto-brief-opencode-go-roi.md)

### 1. Experiment A — 4-하네스 성능 매트릭스 (`glm-5.3-flash`, `thinking=low`, `max_turns=10`)

![4-하네스 성능 매트릭스: 부팅 · 토큰 · 프로브 · CUBRID PR 리뷰 속도](07-4harness-overhead-and-speed.png){width=800}

| 하네스 | 부팅 중앙값 | 프로브 1턴 토큰 | 5-PR 완주 | 평균 / 중앙 시간 | 문법 Greptile (F/L PR) | 의미 Greptile (`6건`) | 리스트 단가 |
|---|---:|---:|---:|---:|---|---|---:|
| **`pi` (`1.11.0`)** | 391.95 ms | **1,496** | **5/5** | **100.31s / 87.24s** | 5/5 · 5/5 | **3.5 / 6** | **$0.0107/PR** |
| **`omp` (`19.7.0`)** | 1,620.21 ms | 4,961 | **5/5** | 116.03s / 93.62s | 5/5 · 4/5 | 3.0 / 6 | $0.0139/PR |
| **`opencode` (`v2.5.1` clean)** | 136.15 ms | 2,104 | **5/5** | 135.94s / 88.64s | 3/5 · 2/5 | 2.0 / 6 | Go $0 |
| **`codex` (`0.179.0` no-schema)** | **18.47 ms** | 8,088 | 4/5 (1타임아웃) | 235.43s / 194.83s | 1/5 · 0/5 | 1.0 / 6 | Go $0 |

- **`pi` vs `omp`**: `omp`의 1턴 4,961토큰·부팅 1,620ms 오버헤드는 `pi` 코어가 아니라 `omp`의 확장 프롬프트·Bun·`yield` 계층에서 기인함이 분리 검증됐다.
- **`codex`**: OpenCode Go Responses API에서 `--output-schema` 적용 시 첫 턴 도구 호출 0회로 즉시 JSON 반환 종료되는 결함이 확인돼 `--no-schema`로 측정했다.

### 2. Experiment B · C — Greptile · Claude Code 5.5 · OpenCode Go 의미 기반 감사

![Greptile · Claude Code 5.5 · OpenCode Go 정밀 결함 탐지력 vs 비용](08-greptile-claude-opencode-parity.png){width=800}

![Greptile P1/P2 6대 결함 × 11개 구성 정밀 적중 히트맵](09-greptile-bug-heatmap.png){width=800}

| 구성 (하네스 · 모델 · 프롬프트) | 완주 | 평균 시간 | Findings | 의미 Greptile (`6건`) | PR당 리스트 단가 | 5h 쿼터 (5PR) | 비고 |
|---|---:|---:|---:|---:|---:|---:|---|
| **Greptile (기준선)** | 5/5 | - | 7 | **6.0 / 6** | $1.00+ | - | `#9179` 일반파일 `realpath`, `#9205` `partial` 등 6건 |
| **`pi` + Union(`flash` + `glm-5.4`)** | 5/5 | - | 26 | **4.5 / 6** | $0.1757 | ~32.5%p | `#9181`, `#9193-1/2`, `#9217` 정확 + `#9205` 부분 |
| **`pi` + `glm-5.3-flash` (std, low)** | 5/5 | 100.3s | 17 | **3.5 / 6** | **$0.0107** | **~3.5%p** | Opus/Sonnet이 놓친 `#9181`, `#9217` 정확 적중 |
| **`pi` + `glm-5.4` (std, high)** | 5/5 | 201.7s | 9 | 2.0 / 6 | $0.1650 | +29.0%p | `#9193` P1+P2 동시 적중 |
| **`pi` + `glm-5.4` (`deep_audit`, high)** | 5/5 | 199.3s | **6** | 1.5 / 6 | $0.1618 | +27.0%p | 노이즈 최소화(9->6건) |
| **`pi` + `qwen4-max` (std, high)** | 5/5 | 231.6s | 8 | 1.0 / 6 | $0.1649 | +27.0%p | `glm-5.4` 대비 속도·정확도 열세 |
| **`Claude Opus 5.5`** (`Read,Grep,Glob`) | 5/5 | 91.8s | 5 | 1.0 / 6 | $0.7309 | - | `#9193-G1` 적중, `#9217` 35턴($1.54) 후 0건 |
| **`Claude Sonnet 5.5`** (`Read,Grep,Glob`) | 5/5 | **16.4s** | 4 | 0.5 / 6 | $0.1091 | - | `#9217` 부분 적중(`14470`), 나머지 미탐 |

- **쿼터 한계**: `glm-5.3-flash`는 5시간 창당 약 140 PR 처리가 가능하나, 플래그십(`glm-5.4`, `qwen4-max`)은 5 PR당 5시간 쿼터를 27~29%p 소모해 실험 중 5시간 쿼터가 98.0%(월간 26.0%)에 도달했다.

### 3. Experiment D — 공개 CBRD JIRA 중복 이슈 판별 30건 실측

![Experiment D: 공개 CBRD JIRA 중복 이슈 판별 (30건) 성능 vs 비용](10-jira-dup-cost-accuracy.png){width=800}

| 모델 | Accuracy | Precision | Recall | F1 | 텍스트 판별 가능 9건 | 중앙 지연 | 1,000건당 단가 |
|---|---:|---:|---:|---:|---:|---:|---:|
| **`glm-5.3-flash`** (Go) | 0.733 | 0.818 | **0.600** | 0.692 | **9 / 9 (100%)** | **2.67s** | **$0.29** |
| **`glm-5.4`** (Go) | **0.767** | **1.000** | 0.533 | **0.696** | 8 / 9 (89%) | 10.57s | $8.36 |
| **`claude-sonnet-5-5`** | 0.700 | 0.875 | 0.467 | 0.609 | 7 / 9 (78%) | 4.29s | $21.09 |
| **`qwen3.8-flash`** (Go) | 0.633 | **1.000** | 0.267 | 0.421 | 4 / 9 (44%) | 10.13s | $0.93 |

- 양성 15건 중 6건은 사후 분석 코멘트에만 원인이 있어 본문만 입력받은 4개 모델 모두 놓쳤으며, 본문 판별 가능 9건에서는 `glm-5.3-flash`가 100%를 기록했다.

### 4. 회사 도입 TCO · ROI 및 보안 거버넌스

| 구성 시나리오 (10인 팀 기준) | 월간 / 연간 비용 | 기대 효과 |
|---|---|---|
| 기존: Claude Max($100/인) + Greptile($30/인) | $1,300 / $15,600 | 고난도 설계 + 최종 PR 리뷰 |
| 제안: 기존 + OpenCode Go 전사 오프로드(+$10/인) | +$100 / +$1,200 | 사전 PR 점검·재현·반복 배치 오프로드(Greptile 30% 절감 및 Ultra 억제 시 비용 중립~절감) |

- **거버넌스 경계**: 모델별 데이터 보존/학습 정책(`opencode.ai/docs/go/#privacy`) 및 글로벌 리전 설정 검증 전까지는 **공개 `CUBRID/cubrid` 및 공개 `jira.cubrid.org` CBRD에만 한정**하고, 핵심 리뷰어 3~5인 파일럿($30~$50/월)부터 단계적으로 확대한다.
