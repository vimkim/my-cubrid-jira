# [Epic] 서버 코드의 C++ 예외가 C 에러코드 경계를 넘지 않도록 전수조사하고 catch / 예외 안전 처리를 정비한다

**한 줄 요약**: STL 컨테이너 등이 던지는 C++ 예외(주로 `std::bad_alloc`)가 C 에러코드 경계를 넘어 서버를 abort 시키는 경로가 있다. 이를 모듈별로 전수조사하고, 1차 `src/storage`, 2차 전체 모듈 순서로 catch, 에러코드 변환, 사전 할당으로 정비하는 상위 관리 이슈다.

## Issue Triage

**이슈 수행 목적**: 서버 코드에서 C++ 예외가 에러코드를 반환하는 함수 밖으로 새어 나가지 않게 한다. 메모리 부족 같은 실패가 서버 abort 대신 해당 요청의 `ER_OUT_OF_VIRTUAL_MEMORY` 오류로 끝나게 하고, 페이지 래치, 락, 시스템 오퍼레이션을 쥔 구간에서는 예외가 아예 발생하지 않게 한다.

**이슈 수행 이유**: CUBRID 는 `.c` 파일도 C++ 로 컴파일하고 모듈 경계는 C 에러코드로 동작한다. 그러나 `std::vector`, `std::map`, `std::function` 등 예외를 던지는 코드가 늘었다. 서버에는 예외를 받는 top-level 처리가 없어서, 새어 나간 예외는 모두 `std::terminate` 로 서버를 abort 시킨다. `src/storage` 조사(develop `ee957d8b63`)에서는 페이지 래치, mutex, LOG_CS, 복구 postpone 경로, worker task 진입점에서 예외가 날 수 있는 지점이 16곳 확인되었다.

**영향**: 메모리가 부족해지면 요청 하나가 실패하는 대신 서버 전체가 abort 되고 재시작과 crash recovery 를 거친다. 모든 세션이 끊긴다. 예외가 래치나 mutex 를 쥔 채 C 프레임을 통과하면 abort 전에 해제가 생략되어 hang 이나 use-after-free 로 이어질 수 있다. 실제 발생 빈도는 메모리 부족 상황에 한정되지만, 실패한 결과가 서버 전체로 번진다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 1차 storage 조사가 제안한 방향(아래 Description)을 ANALYSIS 후보로 삼는다.

---

## Description

### 현재 동작

- 서버(SERVER_MODE)에서 `memory_wrapper.hpp` 를 include 한 소스의 `new T` 는 noexcept 할당 함수로 바뀌어 실패하면 NULL 을 돌려준다([CBRD-25692](https://jira.cubrid.org/browse/CBRD-25692)). 반면 STL 컨테이너, 헤더/템플릿 안의 `new`, SA_MODE 와 ASan 빌드의 `new` 는 실패하면 `std::bad_alloc` 을 던진다. 같은 코드가 빌드 모드와 위치에 따라 서로 다른 방식으로 실패한다.
- worker/daemon 진입점, 네트워크 요청 처리, 서버 부트, SA 유틸리티 어디에도 top-level `catch` 나 `std::set_terminate` 가 없다. 빠져나간 예외는 `std::terminate` → `abort` → core 생성 → `cub_master` 자동 재시작으로 끝난다.
- `.c` 코드는 RAII 를 쓰지 않는다. 예외가 C 프레임을 통과하면 `pgbuf_unfix`, 락/래치/critical section 해제, 시스템 오퍼레이션 종료를 건너뛴다.
- 엔진 규칙(`src/AGENTS.md`, `src/storage/AGENTS.md`)은 "C 경계를 넘기지 말고 호출 지점에서 `er_set` 과 에러코드로 바꾼다"고 정하고 있다. 그러나 이를 지원하는 공통 helper 는 없다. storage 밖에서는 약 81곳이 각자 try/catch 를 쓴다.

### 1차 조사 결과 요약 (`src/storage`, develop `ee957d8b63`)

| 구분 | 건수 | 대표 사례 |
|---|---:|---|
| R1: 래치, fix, 락, mutex, sysop, 복구, worker 진입점을 쥔 채 예외가 날 수 있음 | 16 | file tracker 페이지 WRITE 래치 아래의 `unordered_map::emplace`, `qctx->mtx` 를 쥔 채 `new callable_task(std::bind(...))`, 복구 postpone 의 `std::vector` |
| R2: catch 없이 C 에러코드 경계로 새어 나감 | 7 | `heap_attrinfo_transform_to_disk` 래퍼, `record_descriptor` resize, restoredb 의 `std::map` |
| R3: 국소 처리됨 또는 부트 경로 | 28 | OOS 경로(모든 공개 진입점이 `bad_alloc` 을 에러코드로 변환) |
| R4: 할당이 아닌 논리 예외 | 4 | 빈 `std::function` 호출, `std::mutex` 의 `system_error` |

- 80개 파일(약 22만 줄) 중 page fix/unfix, 버퍼 교체, flush 데몬, DWB, 디스크 확장, btree 핵심 경로, 복구 함수 대부분에는 예외를 던질 수 있는 구문이 없다.
- 예외가 아닌 메모리 부족 결함도 함께 확인되었다. noexcept `new` 의 NULL 을 검사하지 않는 곳이 약 15곳이고, 실패해도 크기만 기록하는 allocator 가 있다. 둘 다 catch 로 막을 수 없는 SIGSEGV 다. 같은 계열의 실제 결함이 [CBRD-28399](https://jira.cubrid.org/browse/CBRD-28399) 다.

### 필요한 결과

- 모듈별로 예외 발생 가능 지점을 전수조사한다. R1/R2 는 모두 처리하고, R3/R4 는 판단 근거를 남긴다.
- 래치, fix, 락, sysop 구간에서는 할당을 구간 밖으로 옮기거나 없앤다. 에러코드 경계에서는 공통 helper 로 `ER_OUT_OF_VIRTUAL_MEMORY` 로 변환한다.
- 서버 모드와 SA/ASan 모드에서 `new` 실패가 같은 결과(에러 반환)가 되게 한다.
- 처리한 경계마다 메모리 할당 실패를 주입하는 테스트를 둔다.

### 진행 단계 (Sub-task 후보)

1. **1차 storage**: `src/storage` 의 R1/R2 정비, 공통 변환 helper, 장애 주입 테스트 기반.
2. **공급원 모듈 수정**: storage 쪽 catch 로는 해결되지 않는 할당 공급원을 각 모듈에서 nothrow 로 만든다.
   - `er_stack_push` (error manager): 매 push 마다 할당한다.
   - cubthread `push_task`: deque 가 커질 때 할당하고, worker `execute()` 에 catch 가 없다.
   - `px_sort.h` 병렬 dispatch 매크로
   - `log_append_postpone` 의 postpone cache
   - `cubmem` block allocator 의 실패 처리
3. **2차 전체 모듈**: transaction, query, optimizer, object, communication, sp 등으로 같은 조사와 정비를 확대한다.

### 관련 이슈

- [CBRD-21803](https://jira.cubrid.org/browse/CBRD-21803) (Open): NULL 검사 대신 C++ 예외와 태스크 진입점 catch 로 메모리 실패를 다루자는 2018년 제안이다. 이 Epic 은 C 에러코드 경계를 유지하면서 예외가 그 경계를 넘지 않게 하는 방향이어서 서로 다르다. ANALYSIS 단계에서 CBRD-21803 의 종결 또는 대체 여부를 함께 결정한다.
- [CBRD-25692](https://jira.cubrid.org/browse/CBRD-25692): 서버 `new` 를 noexcept(NULL 반환)로 바꾼 결정이다. 현재 정책의 근거다.
- [CBRD-26412](https://jira.cubrid.org/browse/CBRD-26412): worker pool 범위의 null guard 다. "STL 을 쓰는 한 바깥에서 예외를 처리하지 않으면 막기 어렵다"는 코멘트가 이 Epic 의 문제의식과 같다.
- [CBRD-28399](https://jira.cubrid.org/browse/CBRD-28399): 레코드 버퍼 할당 실패 시 NULL 역참조로 서버가 비정상 종료된 결함이다. 두 실패 모델(NULL 반환과 예외)이 섞여 난 실제 사례다.

### Acceptance Criteria

- 1차와 2차 Sub-task 가 `develop` 에 반영된다. 각 모듈의 R1/R2 지점이 처리되었거나, 처리하지 않는 근거가 Sub-task 에 기록된다.
- 처리한 경계에 메모리 할당 실패를 주입하는 테스트가 있고, 서버가 abort 없이 해당 요청을 `ER_OUT_OF_VIRTUAL_MEMORY` 로 끝낸다.
- CUBRID GitHub Actions CI 가 통과한다.
