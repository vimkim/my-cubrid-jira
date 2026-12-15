# [Scan][Clang-Tidy] src/ 선별 bugprone-* 정적 분석 및 트리아지

**한 줄 요약**: CUBRID `src/` 전체 번역 단위에 선별된 `bugprone-*` `clang-tidy` 23.1.5 규칙을 적용하고, `realloc` 오용·문자열 경계·논리 결함 후보를 소스 검증해 이슈화한다.

## Issue Triage

**이슈 수행 목적**: 노이즈 규칙(`cert-*`, `bugprone-throwing-static-initialization` 등)을 제외한 선별 `bugprone-*` 룰셋을 `src/` 전체에 실행해 실제 결함을 찾아낸다.

**이슈 수행 이유**: `src/transaction/` 파일럿에서 `cert-*`를 끈 선별 `bugprone-*` 룰셋이 `realloc` 포인터 덮어쓰기 직후 NULL 역참조(`log_applier.c:2942-2943`) 및 다수의 `realloc` 누수를 정확히 검출했다.

**영향**: 수만 건에 달하는 스타일/규칙 노이즈를 차단한 채 고신뢰 메모리·문자열·분기 오류만 집중 검토할 수 있다.

**이슈 수행 방안**: TBD - `compile_commands.json` 기반 `clang-tidy` 선별 룰 실행 후 4단계 트리아지로 실제 결함과 패턴 묶음을 선별한다.

---

## AI-Generated Context

## Description

[CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952) Phase 2 실행 작업이다. `src/`(`src/heaplayers/`, `src/win_tools/` 제외) 번역 단위를 대상으로 `clang-tidy` `23.1.5`의 선별 `bugprone-*` 룰을 실행하고, `realloc` 오용, `not-null-terminated-result`, `use-after-move`, `dangling-handle`, `sizeof-expression` 등 고신뢰 경고를 우선 검증한다.

## Deliverables

- `src/` `clang-tidy` 선별 룰 실행 결과 및 규칙별 히트 집계
- 소스 검증을 통과한 `Confirmed Tier 1 / Tier 2` 결함 목록 및 `[Bug][<module>]` Sub-task 연계
