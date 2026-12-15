# [Scan][Clang-SA] src/ 전체 정적 분석 및 트리아지

**한 줄 요약**: CUBRID `src/` 전체 번역 단위에 Clang Static Analyzer 23.1.5 경로 민감 분석을 실행하고, `DeadStores` 및 `memory_wrapper.hpp` 오탐을 분리해 실제 메모리·자원·NULL 역참조 결함을 검증한다.

## Issue Triage

**이슈 수행 목적**: `compile_commands.json` 기반 경로 민감 심볼릭 실행을 `src/` 전체에 적용해 메모리 누수, Use-After-Free, 파일 핸들 누수, NULL 역참조 결함을 추출한다.

**이슈 수행 이유**: `src/transaction/` 파일럿에서 Clang Static Analyzer가 `fopen` 핸들 누수, 큐 `consume()` 후 NULL 역참조, 초기화 실패 경로 `malloc` 누수 등 5건의 실제 결함을 단독 포착했다.

**영향**: `deadcode.DeadStores`와 `memory_wrapper.hpp` 유래 `unix.MismatchedDeallocator` 오탐을 체계적으로 분리하면 높은 정밀도로 메모리·리소스 결함을 발굴할 수 있다.

**이슈 수행 방안**: TBD - 각 `src/` 번역 단위에 `clang++ --analyze -Xanalyzer -analyzer-output=sarif`를 실행하고, SARIF 결과를 4단계 트리아지로 검증한다.

---

## AI-Generated Context

## Description

[CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952) Phase 2 실행 작업이다. `src/`(`src/heaplayers/`, `src/win_tools/` 제외) 번역 단위를 대상으로 Clang Static Analyzer `23.1.5`를 실행해 SARIF 출력을 수집하고, `deadcode.DeadStores` 및 `memory_wrapper.hpp` 전역 `operator new[]` 오탐을 제외한 고신뢰 경고를 소스 검증한다.

## Deliverables

- `src/` Clang Static Analyzer SARIF 결과 및 체커별 집계
- 소스 검증을 통과한 `Confirmed Tier 1 / Tier 2` 결함 목록 및 `[Bug][<module>]` Sub-task 연계
