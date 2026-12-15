# [Scan][Cppcheck] src/ 필터 정적 분석 및 트리아지

**한 줄 요약**: 컴파일러 매크로를 보완한 Cppcheck 2.22.0을 `src/` 전체에 실행하고, 고노이즈 규칙과 SARIF 레벨 왜곡을 보정한 뒤 실제 결함 후보를 소스 검증한다.

## Issue Triage

**이슈 수행 목적**: PR 변경 파일 한정 CI보다 최신인 Cppcheck 2.22.0을 `src/` 전체에 실행해 널 역참조·미초기화·음수 인덱스·포맷 불일치·`error` 등급 결함을 점검한다.

**이슈 수행 이유**: 파일럿에서 컴파일러 기본 매크로(`__GNUC__` 등) 미전달 시 헤더 가드로 전 TU가 생략되고, `uninitMemberVar*` 등 5개 규칙이 95% 이상의 노이즈를 차지함을 확인했다.

**영향**: 컴파일러 매크로 지정과 XML/규칙 화이트리스트 필터를 적용해 기존 PR 체크가 놓친 기존 코드베이스의 실질 결함을 골라낼 수 있다.

**이슈 수행 방안**: TBD - `compile_commands.json` 및 `.github/workflows/cppcheck-spr-list` 기반으로 전체 `src/` XML 결과를 수집한 뒤 고신뢰 룰 위주로 검증한다.

---

## AI-Generated Context

## Description

[CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952) Phase 2 실행 작업이다. `src/`(`src/heaplayers/`, `src/win_tools/` 제외)에 대해 Cppcheck `2.22.0` (`--enable=warning,performance,portability`, 컴파일러 매크로 명시)을 실행하고, SARIF 레벨 역전 문제를 피해 XML 결과를 파싱해 `error` 등급 및 고신뢰 규칙만 4단계 트리아지한다.

## Deliverables

- `src/` Cppcheck XML 실행 결과 및 필터 전후 규칙별 집계
- 소스 검증을 통과한 `Confirmed Tier 1 / Tier 2` 결함 목록 및 `[Bug][<module>]` Sub-task 연계
