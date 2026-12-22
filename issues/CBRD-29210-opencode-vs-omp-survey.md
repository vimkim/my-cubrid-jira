# [Survey] opencode vs omp 하네스 아키텍처·오버헤드·공정 벤치마크 비교

**한 줄 요약**: 상위 EPIC [CBRD-29207](https://jira.cubrid.org/browse/CBRD-29207)의 2차 실험으로, 직전 보고([CBRD-29208](https://jira.cubrid.org/browse/CBRD-29208))에서 상대적으로 `omp`에 치중됐던 검증을 보완해 `opencode` v2.5.1과 `omp` v19.7.0을 동일 격리·스텝 상한·모델 조건에서 아키텍처·토큰 오버헤드·실무 3개 트랙 기준으로 공정 비교한 결과다.

## Issue Triage

**이슈 수행 목적**: `opencode`와 `omp` 두 오픈소스 코딩 에이전트 하네스의 런타임 구조, 플러그인 토큰 오버헤드, 턴 상한 제어 방식, 실전 결함 탐지 속도·정확도 차이를 정량 근거로 규명하고 워크로드별 표준 선택 기준을 수립한다.

**이슈 수행 이유**: 1차 실험([CBRD-29208](https://jira.cubrid.org/browse/CBRD-29208))에서 `opencode`가 PR #9217에서 570초 타임아웃으로 실패했으나, 이는 하네스 본체 한계인지 기본 `oh-my-opencode` 플러그인·프로바이더 라우팅·스텝 상한 미설정 때문인지 분리 검증하지 않으면 하네스 선택이 왜곡될 수 있다.

**영향**: `opencode`의 전역 플러그인을 격리(`plugin: []`)하고 `opencode-go/` 구독 레인과 네이티브 `agent.steps`를 적용하자 1턴 입력이 20,803토큰에서 2,105토큰(9.9배 감소)으로 줄고 공정 비교 10/10건(100%)을 완주했으며, 두 하네스의 상호 보완적 역할 분리 기준을 확보했다.

**이슈 수행 방안**: 순수 실행 효율(속도·토큰·스텝 종료)은 격리된 `opencode`가 `omp`보다 우세하므로 무인 스키마 강제(`--output-schema`)나 `omp usage`가 최우선인 CI 배치만 `omp`를 쓰고, 그 외 경량·대화형·상주 자동화는 Clean 격리 `opencode`를 우선 선택한다. (단, 이후 `codex`·`pi`까지 포함한 4-하네스 확장 비교 [CBRD-29225](https://jira.cubrid.org/browse/CBRD-29225)에서는 `omp` 업스트림인 `pi`가 종합 1위를 기록했다.)

---

## Description

### 최종 판정: 그래서 `opencode` vs `omp` 뭐가 더 좋은가?

- **순수 에이전트 실행 효율은 `opencode` (Clean 격리 모드)의 명확한 우세다.** 공정 비교 6개 쌍 중 **5개 쌍에서 `opencode` clean이 `omp`보다 빨랐고**(PR #9217 `-34%`, Track 2 `-54%`, Track 3 `-21%`), 2-파일 프로브는 **6.59s vs 28.77s(4.4배)**, 1턴 프롬프트는 **2,105 vs 4,939토큰(2.3배 경량)**, 바이너리 부팅은 **102.9ms vs 1,087.0ms(10.6배)**였으며 네이티브 `agent.steps`로 에러 턴 없이 정확히 종료한다.
- **`omp`를 써야 하는 이유는 딱 3가지 CI 가드레일·유틸리티가 최우선일 때뿐이다.** (1) `--output-schema` 기반 런타임 JSON 강제(`yield`), (2) `--no-extensions --max-time --max-cost` 1줄 CLI 격리·예산 상한, (3) `omp usage` 실시간 쿼터 조회 및 내장 `ast_edit`·DAP `debug`·`security_scan`.
- **주의 (`opencode` 격리 필수)**: `opencode`를 기본 설정 그대로 실행하면 `oh-my-opencode` 플러그인이 +18.7K 토큰(9.9배)을 추가해 참패하므로 헤드리스 자동화에서는 반드시 Clean 래퍼(`XDG_CONFIG_HOME` 분리 + `"plugin": []`)가 필요하다.
- **후속 4-하네스 확장 ([CBRD-29225](https://jira.cubrid.org/browse/CBRD-29225))**: `omp`의 4,961토큰·1.6초 부팅 오버헤드는 `pi` 코어가 아니라 `omp` 확장 계층 탓임이 확인됐고, 후속 4-하네스 비교에서는 **`pi` (`1.11.0`)가 1턴 1,496토큰·평균 100.3초·의미 적중 3.5/6으로 종합 1위**를 기록했다.

### 상세 근거 요약 (TL;DR)

- **1차 실험 타임아웃 원인 규명 및 교정**: 기존 `opencode` 실행이 느리고 PR #9217(570.1초)에서 타임아웃됐던 원인은 하네스 자체 결함이 아니라 (1) 기본 로드된 `oh-my-opencode` 플러그인의 **+18.7K 토큰 오버헤드**(2,105 vs 20,803토큰), (2) `opencode-go/` 대신 `opencode/` 종량 경로로의 잘못된 치환, (3) 에이전트 `steps` 상한 미설정 때문이었다.
- **격리 후 공정 1:1 대결 (`10/10` 100% 완주)**: `XDG_CONFIG_HOME` 분리 + `"plugin": []` + `agent.steps: 10` + 읽기/쓰기 `permission` 화이트리스트를 적용해 동일 모델(`glm-5.3-flash`, `qwen3.8-flash`)·동일 `thinking`·동일 10턴 상한으로 비교한 결과, **6개 공정 비교 쌍 중 5개 쌍에서 `opencode` clean 모드가 `omp`보다 빠르게 완주**했다(PR #9217 -34%, Track 2 이슈 재현 -54%, Track 3 위생 패치 -21%).
- **역할 분담(단일 승자 없음)**:
  - **`omp` (CI·배치 가드레일 강점)**: `--output-schema` 기반 JSON 강제(`yield`), `--max-time`·`--max-cost` 상한, `--no-extensions --no-skills --no-rules` 1줄 CLI 격리, 내장 `ast_edit`·`debug`(DAP)·`security_scan`·`omp usage` 실시간 쿼터 조회를 제공한다.
  - **`opencode` (상주 서비스·경량 스텝 제어 강점)**: 239MB 네이티브 ELF(`--version` 102.9ms vs `omp` 1087.0ms), 상주 서버(`opencode service`, warm 106.9ms), Web/API(`serve`), MCP/플러그인 생태계를 제공하며 Clean 모드 시 1턴 프롬프트가 더 가볍고(2,105 vs 4,939토큰) `agent.steps`로 에러 턴 없이 정확히 지정 스텝에서 종료한다.
- **구독 쿼터 소모**: 프로브 4회 + Track 1·2·3 본 실험 10회를 모두 실행한 뒤에도 OpenCode Go 월간 쿼터는 **6.0% 유지(+0.0%p)**, 주간 쿼터는 **12.0% -> 13.0%(+1.0%p)**만 증가했다.

### 전체 보고서 및 차트
- 아키텍처 대조표, 프로브 로그, PR별 정성 결함 매칭 근거, Clean 격리 실행 레시피 전문은 [my-cubrid-docs 보고서](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/opencode-vs-omp-survey.md)에 정리했다.

![하네스 오버헤드 실측: 부팅 지연 · 1턴 토큰 · KV 캐시 적중률](04-harness-overhead-and-cache.png){width=800}

### 1. 아키텍처 및 무비용 부팅·오버헤드 실측

- **실행 구조 차이**: `omp v19.7.0`은 Bun 기반 단일 프로세스 CLI(21MB `cli.js`, `~/.omp/agent/agent.db` 184KB)이고, `opencode v2.5.1`은 네이티브 ELF 바이너리(239MB, `~/.local/share/opencode/opencode.db` 63MB) 기반 클라이언트-서버 구조로 `opencode service` 백그라운드 데몬 또는 `--standalone`(호출마다 `serve --stdio` 기동)으로 동작한다.
- **무비용(Zero-LLM) 실행 지연 (5회 중앙값)**:
  - `opencode --version`: **102.9ms** vs `omp --version`: **1,087.0ms** (10.6배 차이)
  - `opencode debug agents` (warm 상주 서비스): **106.9ms** vs `--standalone` clean: **1,819.0ms** vs `--standalone` OMO 포함: **2,090.7ms**
  - `omp render-system`: clean **1,691.1ms**, default **1,740.1ms** (84,022B, 약 21.1K GLM-5 토큰)
- **2-파일 읽기 제어 프로브 (`Probe A~D`, `glm-5.3-flash#low`)**:
  - `opencode` clean (`plugin: []`, `opencode-go/`): **6.59s**, 2턴, 1턴 입력 **2,105토큰**, 출력 48토큰
  - `omp` clean (`--tools read,grep,glob,lsp`, `--output-schema`): **28.77s**, 3턴, 1턴 입력 **4,939토큰**, 출력 997토큰
  - `opencode` default (`oh-my-opencode` 포함): **6.72s**, 2턴, 1턴 입력 **20,803토큰** (9.9배 비대화)
  - `opencode` clean (`opencode/` 치환 경로): **7.05s**, 보고 비용 `$0.00126` (구독 레인 `opencode-go/` 유지 시 `$0.00000` 보고)

### 2. Track 1 · 2 · 3 공정 1:1 대결 실측 (`go-glm-fast` · `go-qwen-fast`)

![Track 1 · 2 · 3 공정 1:1 대결: omp vs opencode (Clean 격리)](05-harness-head-to-head.png){width=800}

#### Track 1: 공개 `CUBRID/cubrid` PR 리뷰 (`--thinking low`, 10턴/스텝 상한, `--timeout 420`, `GH_TOKEN` 제거)

| PR | 설정 그룹 | 하네스 | 모델 | 상태 | 시간 | 턴(초/턴) | 1턴 입력 | 캐시 적중률 | Findings | Greptile (F/L) | Human (F/L) |
|---|---|---|---|---|---:|---:|---:|---:|---:|---:|---:|
| [#9171](https://github.com/CUBRID/cubrid/pull/9171) | 기존 미튜닝 | `opencode` (OMO) | `glm-5.3-flash` | `ok` | 363.05s | 11 (33.0s) | 26,173 | 77.2% | 2 | 1/0 (of 3) | 1/0 (of 2) |
| [#9171](https://github.com/CUBRID/cubrid/pull/9171) | **공정 비교** | **`omp`** | `glm-5.3-flash` | `ok` | **135.05s** | 6 (22.5s) | 10,636 | 57.8% | 1 | 1/0 (of 3) | 1/0 (of 2) |
| [#9171](https://github.com/CUBRID/cubrid/pull/9171) | **공정 비교** | **`opencode` clean** | `glm-5.3-flash` | `ok` | 166.29s | 9 (18.5s) | **7,470** | 67.3% | 1 | 1/0 (of 3) | 1/0 (of 2) |
| [#9208](https://github.com/CUBRID/cubrid/pull/9208) | **공정 비교** | **`omp`** | `glm-5.3-flash` | `ok` | 183.06s | 11 (16.6s) | 8,465 | 72.9% | 2 | **1/1** (of 1) | **1/1** (of 4) |
| [#9208](https://github.com/CUBRID/cubrid/pull/9208) | **공정 비교** | **`opencode` clean** | `glm-5.3-flash` | `ok` | **150.25s** | 10 (15.0s) | **5,299** | 73.0% | 3 | 1/0 (of 1) | 1/0 (of 4) |
| [#9208](https://github.com/CUBRID/cubrid/pull/9208) | **공정 교차(Qwen)** | **`omp`** | `qwen3.8-flash` | `ok` | 222.59s | 11 (20.2s) | 9,065 | 86.0% | 3 | 1/0 (of 1) | 1/0 (of 4) |
| [#9208](https://github.com/CUBRID/cubrid/pull/9208) | **공정 교차(Qwen)** | **`opencode` clean** | `qwen3.8-flash` | `ok` | **213.55s** | 10 (21.4s) | **5,741** | 64.1% | 4 | **1/1** (of 1) | **1/1** (of 4) |
| [#9217](https://github.com/CUBRID/cubrid/pull/9217) | 기존 미튜닝 | `opencode` (OMO) | `glm-5.3-flash` | `timeout` | 570.08s | 11 (51.8s) | 31,268 | 73.9% | 0 | 0/0 (of 1) | 0/0 (of 13) |
| [#9217](https://github.com/CUBRID/cubrid/pull/9217) | **공정 비교** | **`omp`** | `glm-5.3-flash` | `ok` | 284.56s | 14 (20.3s) | 15,734 | 79.5% | 6 | 1/0 (of 1) | 1/0 (of 13) |
| [#9217](https://github.com/CUBRID/cubrid/pull/9217) | **공정 비교** | **`opencode` clean** | `glm-5.3-flash` | `ok` | **187.13s** | 10 (18.7s) | **12,568** | 72.9% | 4 | 1/0 (of 1) | **1/4** (of 13) |

- **PR #9217 적중**: 미튜닝 `opencode`가 570초 타임아웃으로 실패했던 동일 PR에서 `opencode` clean은 **187.13s** 만에 완주하며 사람 리뷰어가 지적한 `src/query/query_executor.c:14552` (`qexec_nl_batch_reset` plain=true 상태 불일치)를 정밀 적중(**Human 1/4 라인 매칭**)했다.
- **PR #9208 적중**: GLM에서는 `omp`가 `query_manager.c:693` (`xasl_ent` NULL 체크 누락) Greptile/사람 **1/1** 라인을 적중했고, Qwen3.8-Flash에서는 `opencode` clean이 `query_manager.c:693` **1/1** + `:648` mutex 누수 데드락을 동시 포착했다.

#### Track 2(이슈 재현) · Track 3(레포 위생) (`go-glm-fast`, `--thinking high`, `--timeout 300`)

| 트랙 | 하네스 | 상태 | 시간 | 스텝/턴 | 1턴 입력 | JSON 유효 | 핵심 결과 |
|---|---|---|---:|---:|---:|---|---|
| Track 2 (이슈 재현) | `omp` | `ok` | 100.62s | 14 | 7,969 | 유효 (`yield`) | `reproduced: true` (`score_reviews.py:125-146`) |
| Track 2 (이슈 재현) | **`opencode` clean** | `ok` | **46.29s** (-54%) | **8** | **3,466** | 유효 (fenced) | `reproduced: true` (`score_reviews.py:138-143`, `:80-81`, `:41`) |
| Track 3 (레포 위생) | `omp` | `ok` | 114.78s | 20 | 7,422 | 유효 (`yield`) | `has_patch: true` (`README.md` `lsp` 누락 1건 수정) |
| Track 3 (레포 위생) | **`opencode` clean** | `ok` | **90.34s** (-21%) | **13** | **3,449** | 유효 (fenced) | `has_patch: true` (`README.md` `lsp` + 브랜치명 `YYYY-MM-DD-<pid>` 2건 패치, `--advisor` 제안 분리) |

### 3. 실무 선택 기준 및 역할 분담

![하네스 역량 비교 및 실무 선택 매트릭스 (opencode vs omp)](06-harness-decision-matrix.png){width=800}

1. **`omp` 선택 기준 (무인 CI · 스키마/예산 강제 배치)**: `--output-schema`로 출력 계약을 강제하고 `--max-time`·`--max-cost` 상한과 `--no-extensions --no-skills --no-rules` 1줄 CLI 격리가 필요하며, `ast_edit`·`debug`(DAP)·`security_scan`·`omp usage`를 활용해야 하는 경우 적합하다.
2. **`opencode` 선택 기준 (상주 서비스 · 대화형 · 경량 스텝 제어)**: `opencode service` 상주 서버(106.9ms 응답), Web/API(`serve`), MCP/플러그인(`oh-my-openagent`) 기반 대화형 워크플로에 강점이 있다. Headless 배치에 쓸 때는 `XDG_CONFIG_HOME` 분리 + `"plugin": []` + `agent.steps` + `opencode-go/` 보존 설정을 적용해야 불필요한 +18.7K 토큰 오버헤드와 타임아웃을 막을 수 있다.
