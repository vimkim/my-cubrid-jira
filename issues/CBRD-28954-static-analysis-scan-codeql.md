# [Scan][CodeQL] src/ 전체 정적 분석 및 트리아지

**한 줄 요약**: CUBRID `src/` 전체 코드베이스에 CodeQL 2.27.4 정적 분석을 실행하고, 검출된 경고를 소스 컨텍스트로 검증해 실제 결함만 `[Bug][<module>]` Sub-task로 분리한다.

## Issue Triage

**이슈 수행 목적**: `src/` 전체 C/C++ 소스를 대상으로 CodeQL 고정밀 쿼리 스위트(59개)를 실행하고, 오탐을 거른 검증 결함을 도출한다.

**이슈 수행 이유**: `src/transaction/` 파일럿에서 CodeQL이 `er_set()` 가변인자 인자 개수 누락 및 48비트 `LOG_PAGEID` 32비트 절단 등 다른 도구가 놓친 결함을 100% 정밀도로 검출했다.

**영향**: 전체 `src/` 대상 스캔과 트리아지를 통해 타입 절단·포맷 인자 불일치·메모리 수명·버퍼 경계 결함을 누락 없이 찾아낼 수 있다.

**이슈 수행 방안**: TBD - 실행 커밋 기준선에서 traced DB(또는 필요 시 `--build-mode=none`)로 SARIF 결과를 수집하고 4단계 트리아지로 검증한다.

---

## AI-Generated Context

## Description

[CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952) Phase 2 실행 작업이다. `src/`(서드파티 `src/heaplayers/` 및 Windows 전용 `src/win_tools/` 제외)에 대해 CodeQL `2.27.4` (`codeql/cpp-queries` `1.10.0` 기반 59개 저노이즈 버그 쿼리)를 실행하고 SARIF 2.1.0 결과를 트리아지한다.

## Deliverables

- `src/` CodeQL SARIF 2.1.0 스캔 결과 및 룰별 히트 집계
- 소스 검증을 통과한 `Confirmed Tier 1 / Tier 2` 결함 목록 및 `[Bug][<module>]` Sub-task 연계
