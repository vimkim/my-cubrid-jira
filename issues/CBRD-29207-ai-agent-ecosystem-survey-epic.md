# [EPIC] [Survey] AI 코딩 에이전트 모델·하네스 에코시스템 및 비용 효율화 서베이

**한 줄 요약**: 단일 벤더 CLI(Claude Code·Codex 등)와 리뷰 봇(Greptile) 종속을 낮추고, 모델(API/구독/로컬)과 하네스(런타임)를 분리해 CUBRID 개발·리뷰·재현·저장소 위생 자동화의 비용 대비 실효성을 검증하는 EPIC 서베이 이슈다.

## Issue Triage

**이슈 수행 목적**: 다양한 코딩 모델과 에이전트 하네스 조합의 결함 탐지력, 완주율, 쿼터/비용 구조를 실측해 실무 보조·오프로드 자동화 계층의 표준 구성을 확립한다.

**이슈 수행 이유**: 고비용 단일 구독(Claude Max/Ultra)이나 종량제 리뷰 크레딧(Greptile)만으로는 PR 사전 점검, 에러 로그 자동 재현, 야간 저장소 위생 점검 같은 반복 자동화를 마음껏 돌리기 어렵고, 모델·하네스 변화 속도도 빨라 정량 비교 기반이 필요하다.

**영향**: 1~3차 및 Claude 5.6 추가 실측 결과 최신 `Claude Sonnet 5.6`(`5.0/6`, `$0.899/PR`)·`Opus 5.6`(`4.0/6`, `$1.551/PR`)은 Greptile(`6.0/6`)에 근접하는 리뷰 정밀도를 입증했고, OpenCode Go($10/월) + `pi`(`1.11.0`) 조합(`pi + Union` `4.5/6` `$0.176/PR`, `pi + flash` `3.5/6` `$0.011/PR`)은 5~84배 낮은 비용으로 PR 사전 점검과 공개 CBRD 중복 판별(1,000건당 `$0.29`, F1 `0.692` — Claude 5.5/5.6 대비 73~145배 저렴)을 흡수하는 계층형 오프로드 실효성을 정량 입증했다. (단, 본 EPIC 범위의 외부 API 실험은 공개 `CUBRID/cubrid` 코드·공개 `jira.cubrid.org` CBRD·개인 저장소로 한정해 사내 비공개 자산 유출을 차단한다.)

**이슈 수행 방안**: 하위 Sub-task([CBRD-29208](https://jira.cubrid.org/browse/CBRD-29208)·[CBRD-29210](https://jira.cubrid.org/browse/CBRD-29210)·[CBRD-29225](https://jira.cubrid.org/browse/CBRD-29225)) 실측과 CTO 요약서([cto-brief-opencode-go-roi.md](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/cto-brief-opencode-go-roi.md))를 기준으로 표준 오프로드 구성을 `pi` + `glm-5.3-flash`로 고정하고 핵심 리뷰어 3~5인 공개 저장소 파일럿부터 단계적 도입을 권고한다.

---

## Description

### 최종 서베이 결론 요약 (CTO 보고 기준, 2026-12-22)

1. **4-하네스 선택 결론 (`pi` > `omp` > `opencode` clean > `codex`)**: 동일 `glm-5.3-flash` · `thinking=low` · `max_turns=10` 기준 공개 PR 5건 매트릭스에서 **`pi`(`1.11.0`)가 5/5 완주, 평균 100.3초(중앙 87.2초), 1턴 1,496토큰, 의미 Greptile 적중 3.5/6(`$0.011/PR`)**으로 1위를 기록했다. `omp`는 `--output-schema`가 필수인 CI 배치 전용이며, `codex`는 OpenCode Go에서 `--output-schema` 적용 시 1턴 도구 미호출 비호환이 확인됐다.
2. **Greptile · Claude Code (5.5 vs 5.6) 대비 성능**:
   - **Claude 5.5 → 5.6 도약**: 동일 5개 PR 의미 감사(6대 결함)에서 `Claude Opus 5.5`(`$0.731/PR`) `1.0/6` · `Claude Sonnet 5.5`(`$0.109/PR`) `0.5/6`에 그쳤으나, 심층 탐색(`144~195턴`)을 수행한 **`Claude Sonnet 5.6`(`$0.899/PR`)이 `5.0/6`**, **`Claude Opus 5.6`(`$1.551/PR`)이 `4.0/6`**으로 Greptile(`6.0/6`)에 바짝 근접했다(`#9179`·`#9205` 정밀 적중 및 `#9217` Human 지적 포착).
   - **OpenCode Go 역할**: **`pi + Union(glm-5.3-flash + glm-5.4)`(`$0.176/PR` 리스트 / Go `$0`)가 `4.5/6`**(Opus 5.6과 대등), **`pi + glm-5.3-flash`(`$0.011/PR` 리스트 / Go `$0`)가 `3.5/6`**을 포착하며 Claude 5.6이 놓친 `#9217` `saved` 누수까지 잡아내 상호 보완성을 보였다.
3. **회사 비용 지불 가치 (TCO · ROI)**: 고가 도구 대체가 아닌 **1인당 월 $10 계층형 오프로드**로 투자 가치가 높다(10인 팀 기준 월 $100 / 연 $1,200 추가 시 Greptile 재리뷰·고가 Claude 턴 절감으로 손익분기 달성). 단, 모델별 데이터 보존 정책(`opencode.ai/docs/go/#privacy`) 확인 전까지 공개 `CUBRID/cubrid`·공개 CBRD에만 적용한다.
4. **JIRA 중복 판별 등 간단 작업 가성비**: 공개 CBRD 30건 실측에서 **`glm-5.3-flash`가 F1 0.692 · 본문 판별 가능 9/9(100%) · 중앙 2.67초 · 1,000건당 `$0.29`**를 기록해 `claude-opus-5-6`(F1 `0.696`, 7/9+사후P01, `$42.18/1k`) · `claude-sonnet-5-6`(F1 `0.636`, 7/9, `$25.60/1k`) · `claude-sonnet-5-5`(F1 `0.609`, 7/9, `$21.09/1k`) 대비 **73~145배 저렴하면서 F1 동급·우위**를 유지했다(`glm-5.4`는 오탐 0건 Precision `1.000`, F1 `0.696`, `$8.36/1k`). 대량 비코딩 배치는 Go 약관 준수를 위해 종량 API(`$0.29/1k`)로 분리 운영을 권장한다.

### 하위 Sub-task 및 보고서 내비게이션

| 구분 | 내용 | 상세 문서 (`my-cubrid-docs`) |
|---|---|---|
| [CBRD-29208](https://jira.cubrid.org/browse/CBRD-29208) | 1차: OpenCode Go($10/월) 모델 평가 · Track 1~3 · 턴 상한 튜닝 (재측정 불필요) | [opencode-go-experiment-report.md](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/opencode-go-experiment-report.md) |
| [CBRD-29210](https://jira.cubrid.org/browse/CBRD-29210) | 2차: `opencode` v2.5.1 clean vs `omp` v19.7.0 공정 1:1 대결 (clean 5승 1패) | [opencode-vs-omp-survey.md](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/opencode-vs-omp-survey.md) |
| [CBRD-29225](https://jira.cubrid.org/browse/CBRD-29225) | 3차: 4-하네스 매트릭스(`pi` 1위) · Greptile/Claude(5.5·5.6) 비교 · JIRA 중복 30건 · CTO ROI | [harness-matrix-and-greptile-parity.md](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/harness-matrix-and-greptile-parity.md) |
| CTO 요약 · 후보 | CTO 의사결정 요약서 & 차기 하네스 후보(`codex`/`pi`/`goose`/`FreeHand`) | [cto-brief-opencode-go-roi.md](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/cto-brief-opencode-go-roi.md) · [opencode-go-harness-candidates.md](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-29207/opencode-go-harness-candidates.md) |

### 배경 및 문제
현재 개발·리뷰 자동화는 벤더 종속 에이전트(Claude CLI, Codex, Greptile 등) 중심으로 운영되고 있다. 이 구조에서는 다음 두 가지 병목이 반복된다.

1. **모델-하네스 결합**: 특정 CLI가 자사 모델이나 고정 워크플로우에 묶여 있어, 작업 난이도나 예산에 맞춰 모델을 유연하게 교체하기 어렵다.
2. **비용·쿼터 비효율**: PR 등록 전 사전 점검, 실패 로그 최소 재현 스크립트 작성, 문서-코드 불일치 점검 같은 반복 백그라운드 작업까지 고가 구독(월 $100~$200)이나 크레딧 기반 리뷰(`$1+/PR`)로 처리하면 비용과 롤링 한도가 빠르게 잠식된다.

### 서베이 범위 (하위 Sub-task 추적 대상)
1. **구독·API 요금제 비교**: 정액 구독(OpenCode Go 등), 종량제 게이트웨이(OpenRouter 등), 무료 티어, 로컬 추론의 실효 단가와 롤링 쿼터 소모율 실측
2. **하네스 런타임 비교 및 튜닝**: `omp`, `opencode` 등 headless 하네스의 툴 구성, 구조화 출력(`--output-schema`), 플러그인 토큰 오버헤드, 하드 턴 상한 및 `thinking` 레벨 튜닝 효과 검증
3. **3개 실무 트랙 검증**:
   - Track 1: 공개 `CUBRID/cubrid` PR 대상 코드리뷰 정확도(Greptile·사람 리뷰·후속 커밋 대조)
   - Track 2: 에러 로그/공개 이슈 기반 최소 재현 스크립트 작성 및 실행 검증
   - Track 3: 개인 저장소 대상 격리 토픽 브랜치 위생 패치 및 테스트 검증
4. **기존 도구와의 역할 분담**: Greptile·Claude CLI를 무리하게 대체하기보다 저비용 오프로드 계층으로 보완하는 운영 아키텍처 정리

### 보안 및 격리 원칙
- 외부 API 기반 서베이에서는 공개 `CUBRID/cubrid` 코드·공개 코멘트와 개인 저장소만 사용한다.
- 사내 비공개 코드, `cubrid-testcases-private-ex`, 사내 JIRA 본문은 외부 API 입력으로 전송하지 않는다.
- 모든 실행은 `GH_TOKEN` 제거 및 읽기 전용/토픽 브랜치 detached worktree 격리 환경에서 수행한다.

### 관련 맥락
- [CBRD-26556](https://jira.cubrid.org/browse/CBRD-26556): `code review bot` (PR 리뷰 봇 중심 기존 조사/실험 모음)
- [CBRD-26724](https://jira.cubrid.org/browse/CBRD-26724): `연구개발본부 발표 - Claude Code Max 적용 경험 쉐어링`
