# [Survey] src/ 대상 정적 분석 도구 서베이 및 파일럿 평가

**한 줄 요약**: `src/transaction/` 39개 번역 단위에 5개 정적 분석 도구를 파일럿 실행하고 미설치 후보 4종을 평가해, Phase 2 전체 `src/` 스캔에 사용할 도구 조합과 오탐 필터 기준을 확정했다.

## Issue Triage

**이슈 수행 목적**: CUBRID `src/` 코드베이스에 적합한 정적 분석 도구 조합, 빌드·컴파일 DB 전제조건, 노이즈 억제 규칙을 실측으로 확정해 후속 전체 스캔과 결함 이슈화의 정밀도를 확보한다.

**이슈 수행 이유**: C/C++ 레거시 매크로·빌드 모드(`SERVER_MODE`, `CS_MODE`, `SA_MODE`)·메모리 래퍼(`memory_wrapper.hpp`) 특성 때문에 기본 옵션으로 도구를 돌리면 대량 오탐이나 조용한 분석 누락이 발생한다.

**영향**: 단일 도구 의존 시 놓치는 가변인자 손상·타입 절단·파일 핸들 누수·`realloc` 후 NULL 역참조 결함을 상호 보완적으로 검출하면서, Phase 2 전체 스캔 시 트리아지 비용을 줄일 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 Phase 2 전체 스캔 Sub-task(`CodeQL`, `Clang-SA`, `Clang-Tidy`, `Cppcheck`) 착수 순서와 우선 모듈을 확정한다.

---

## AI-Generated Context

## Description

`CUBRID/CUBRID` `develop` (`dd84074ab8`)의 `src/transaction/` 39개 번역 단위(`SERVER_MODE` 33, `CS_MODE` 3, `SA_MODE` 3)를 파일럿 대상으로 삼아 로컬 5종 도구를 실측하고, 미설치 4종 도구의 도입 가능성을 함께 평가했다.

### 1. 파일럿 실측 비교 (`src/transaction/`, 39개 TU)

| 도구 | 실행 시간 | Raw 경고 | 필터 후 (`tx` 내) | 파일럿 관찰 및 정밀도 | Phase 2 판정 |
| --- | --- | ---: | ---: | --- | --- |
| CodeQL `2.27.4` (traced, 59개 쿼리) | DB 5m58s + 분석 44.4s | 4 | 4 | `cpp/implicit-bitfield-downcast` 4/4 모두 실제 결함 (`log_manager.c` `er_set` 인자 개수 `2` 누락 3건, `log_recovery.c` `int` 32비트 `pageid` 절단 1건) | 채택 (핵심) |
| Clang Static Analyzer `23.1.5` | 95.76s (16w) | 201 | 44 (`DeadStores` 157 제외) | `fopen` 누수(`log_page_buffer.c:8557`), `consume(tmp)` NULL 역참조(`log_manager.c:17059`), 할당 누수 3건 검출; `memory_wrapper.hpp` `new[]`로 `MismatchedDeallocator` 오탐 5건 | 채택 (핵심) |
| Clang-Tidy `23.1.5` | 15.48s (16w) | 1,898 | 49 (`cert-*`, static-init 제외) | `cert-*`가 96.3% 노이즈; 선별 `bugprone-*`에서 `log_applier.c:2942-2943` `realloc` 후 즉시 NULL 역참조 및 누수 검출 | 채택 (선별 룰) |
| Cppcheck `2.22.0` (`warning,performance,portability`) | 9.34s (`-j16`) | 421 | 20 (전체) / 4 (`tx` 내) | `__GNUC__` 등 매크로 미지정 시 전 TU 스킵; SARIF `warning`→`error` 레벨 역전; `tx` 내 Tier 1/2 없음 | 조건부 채택 |
| GCC `11.5.0` `-fanalyzer` | 16.14s (16w) | 0 | 0 | `.c`를 `g++ -x c++ -std=c++17`로 빌드하므로 GCC 11에서 분석기 미동작 | 보류 |

### 2. 미설치 후보 데스크 서베이

- **CodeChecker `6.29.3`**: Clang-SA·Clang-Tidy·Cppcheck 통합 실행, 위치 기반 중복 제거 및 SARIF/Baseline 비교 지원 → Phase 2b 보조 오케스트레이터로 권장.
- **Semgrep `1.189.0`**: 빠른 AST 패턴 매칭 → `er_set` 인자 누락, `pgbuf_fix`/`pgbuf_unfix` 비대칭 등 CUBRID 고유 불변식 룰로 Phase 2b 도입 권장.
- **Meta Infer / Coverity Scan / PVS-Studio**: 빌드 캡처 비용, 외부 업로드 정책 또는 라이선스 제약으로 이번 캠페인에서는 보류.

### 3. 파일럿에서 확인된 CUBRID 특유 주의사항

- **컴파일 DB 모드 커버리지**: 루트 편집기용 `compile_commands.json`(577건)은 파일당 대표 모드 1개만 포함하며, `CS_MODE`/`SA_MODE` 전용 분기(`log_applier.c` 등)를 전수 포함하려면 `cmake --build`가 생성한 빌드 디렉터리의 `compile_commands.json`(1,534건)을 참조해야 한다. 또한 `3rdparty` 헤더 언팩을 위해 분석 전 최소 1회 빌드가 필요하다.
- **도구 간 직교성**: 파일럿에서 확인된 7건의 실제 결함은 CodeQL, Clang-SA, Clang-Tidy가 서로 다른 위치와 유형으로 나누어 잡았다. 단일 도구만 쓰면 상당수 결함이 누락된다.

## Deliverables

- Phase 2 채택 도구별 `[Scan][<Tool>]` Sub-task 정의 (`CodeQL`, `Clang-SA`, `Clang-Tidy`, `Cppcheck`)
- 도구별 노이즈 억제 목록 및 SARIF 정규화·4단계 트리아지 기준 확정
