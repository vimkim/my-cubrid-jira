# [OOS] [Survey] OOS 페이지 분할(4~64등분) atomic latch 비채택 근거 정리

**한 줄 요약**: 초기 OOS TODO([CBRD-26517](https://jira.cubrid.org/browse/CBRD-26517))에 보류 상태로 남아 있던 "OOS 페이지 4~64등분 atomic latch" 아이디어를 규범 명세([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) §5)와 `develop` 코드 기준으로 검토한 결과, slotted page·페이지 LSA 기반 identity stamp 구조와 충돌하고 상위 계층에서 이미 경합을 회피하고 있어 비채택으로 정리하고 기록으로 남긴다.

## Issue Triage

**이슈 수행 목적**: OOS 데이터 페이지 내부를 4~64개 구역으로 나누어 atomic latch 를 적용하는 방안을 채택하지 않기로 한 아키텍처 판단과 근거를 [CBRD-28508](https://jira.cubrid.org/browse/CBRD-28508) 하위 조사 기록으로 남긴다.

**이슈 수행 이유**: 2026-03-05 설계 공유 피드백에서 나온 아이디어가 [CBRD-26517](https://jira.cubrid.org/browse/CBRD-26517) 에 "현재는 keep, 추후 latch 병목이 심할 경우 고려"로 남아 있고 [CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) §5에도 비규범 보류 제안으로 적혀 있다. 실제로 적용할 수 없는 구조적 제약과 이미 구현된 경합 완화 경로를 정리해 두어야 이후 불필요한 재검토를 막을 수 있다.

**영향**: 별도 코드 수정은 필요 없다. 실제 동시 INSERT·vacuum 환경에서 관측된 경합은 OOS 데이터 페이지 내부 분할이 아니라 파일 헤더·빈 페이지 선택·heap 헤더에서 발생했으며, [CBRD-27827](https://jira.cubrid.org/browse/CBRD-27827)·[CBRD-28378](https://jira.cubrid.org/browse/CBRD-28378)·[CBRD-28022](https://jira.cubrid.org/browse/CBRD-28022)·[CBRD-28278](https://jira.cubrid.org/browse/CBRD-28278) 로 대응하고 있다.

**이슈 수행 방안**: 비채택 근거 정리가 목적이므로 신규 구현 없이 본 조사 기록만 남기고 `Won't Do` 로 종결한다.

---

## AI-Generated Context

> 아래는 `CUBRID/cubrid` `origin/develop` (`0e61c6cdb8`) 소스와 OOS 규범 명세([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315))를 확인해 정리한 비채택 근거다.

## Description

### 초기 제안 배경 ([CBRD-26517](https://jira.cubrid.org/browse/CBRD-26517) 26/3/5 피드백)

OOS 파일이 한 페이지에 여러 청크 레코드를 담는 slotted page 를 사용하므로, 서로 다른 트랜잭션이 같은 OOS 페이지에 접근할 때 페이지 래치 경합이 생길 경우 페이지를 4~64등분해 구역별 atomic latch 를 적용하자는 아이디어가 제시되었다.

### 비채택 근거 (4가지)

1. **Slotted page 의 페이지 전역 메타데이터 결합**: `SPAGE_HEADER` (`src/storage/slotted_page.h:64-82`)의 `num_slots`, `num_records`, `total_free`, `cont_free`, `offset_to_free_area`, 페이지 끝에서 역방향으로 자라는 슬롯 배열, 그리고 단편화 회수를 위해 페이지 내 모든 레코드를 재배치하는 `spage_compact()` (`src/storage/slotted_page.c:1320`)는 모두 페이지 전체가 공유하는 전역 상태다. 표준 `PAGE_OOS` slotted page 위에서는 페이지 내부를 4~64구역으로 나누더라도 전역 헤더와 슬롯 배열 경합 없이는 동시 insert·delete·compact 를 수행할 수 없다.
2. **고정 구역 분할이 OOS 핵심 워크로드(대용량 컬럼)와 충돌**: 16KB OOS 페이지를 4등분(약 4KB), 16등분(약 1KB), 64등분(약 256B)으로 고정 분할하면 단일 청크에 들어갈 수 있는 최대 payload 가 급감한다. OOS 는 애초에 4KB 이상 큰 가변 값을 저장하기 위한 구조이므로, 구역 크기를 줄이면 같은 값을 저장할 때 청크 수·32B `OOS_RECORD_HEADER` 오버헤드·WAL 로그·읽기 시 `pgbuf_fix` 횟수·내부 단편화가 모두 급증한다.
3. **페이지 버퍼(`PGBUF_BCB`)·WAL 페이지 LSA·OOS identity stamp 의 페이지 단위 계약**: CUBRID `PGBUF_BCB` (`src/storage/page_buffer.c:503-511`)는 dirty·flush 상태, `oldest_unflush_lsa`, 페이지 단일 LSA, 체크섬·TDE 암호화를 모두 한 페이지(16KB) 단위로 관리한다. 특히 OOS 는 쓰기 래치 아래에서 관측한 페이지 LSA(`*pgbuf_get_lsa (page_ptr)`, `src/storage/oos_file.cpp:2797`)를 각 청크의 `identity_stamp` 로 사용한다([CBRD-26950](https://jira.cubrid.org/browse/CBRD-26950), `OOS-ADR-0008`). 같은 페이지에 두 writer 가 구역 래치만으로 동시에 쓰면 단일 페이지 LSA 갱신 순서, redo idempotency, `identity_stamp` 유일성, flush 시점 스냅샷 일관성이 모두 깨지며 이를 해결하려면 `pgbuf`·WAL·복구 계층 전반을 재설계해야 한다.
4. **상위 계층에서 이미 경합을 회피하고 있으며 실제 병목은 다른 지점**:
   - **동시 읽기 (`oos_read`)**: 이미 `PGBUF_BCB` 의 64-bit lock-free `PGBUF_ATOMIC_LATCH` READ fast path(`src/storage/page_buffer.c:377, 507`, [CBRD-26425](https://jira.cubrid.org/browse/CBRD-26425))를 타므로, 경합 없는 읽기는 BCB 뮤텍스조차 잡지 않는다.
   - **동시 쓰기 (`oos_insert`)**: bestspace 및 빈 페이지 후보는 `PGBUF_CONDITIONAL_LATCH`(zero-wait, `src/storage/oos_file.cpp:778, 1215, 1647`)로 탐색해 이미 래치된 페이지를 기다리지 않고 다른 후보나 새 페이지로 우회한다. 또한 한 행의 여러 단일 청크는 [CBRD-27006](https://jira.cubrid.org/browse/CBRD-27006)(`oos_insert_many()` / `oos_insert_single_page_batch()`)으로 한 번의 `pgbuf_fix` 에 묶어 기록한다.
   - **실제 관측된 경합 지점**: 부하 테스트와 최종 리뷰에서 나타난 병목은 단일 OOS 데이터 페이지 내부가 아니라 OOS 파일 헤더 경합([CBRD-27827](https://jira.cubrid.org/browse/CBRD-27827) `Resolved (Fixed)`), 신규 빈 페이지 경합으로 인한 버퍼 고갈([CBRD-28378](https://jira.cubrid.org/browse/CBRD-28378) `Resolved (Fixed)`), vacuum 의 heap 헤더 보유([CBRD-28022](https://jira.cubrid.org/browse/CBRD-28022) `Resolved (Fixed)`), 모든 OOS INSERT 의 heap header WRITE latch 경합([CBRD-28278](https://jira.cubrid.org/browse/CBRD-28278) `Develop`)이었다.

### 관련 이슈

- 상위: [CBRD-28508](https://jira.cubrid.org/browse/CBRD-28508) (`[OOS] [EPIC] TODO 2 - 성능 최적화 및 기능 고도화`)
- 유래: [CBRD-26517](https://jira.cubrid.org/browse/CBRD-26517) (설계 논의 26/3/5 피드백)
- 규범 명세: [CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) (§5 Deferred Capabilities and Proposals)
- 관련 해결·진행 이슈: [CBRD-26425](https://jira.cubrid.org/browse/CBRD-26425), [CBRD-26950](https://jira.cubrid.org/browse/CBRD-26950), [CBRD-27006](https://jira.cubrid.org/browse/CBRD-27006), [CBRD-27827](https://jira.cubrid.org/browse/CBRD-27827), [CBRD-28022](https://jira.cubrid.org/browse/CBRD-28022), [CBRD-28278](https://jira.cubrid.org/browse/CBRD-28278), [CBRD-28378](https://jira.cubrid.org/browse/CBRD-28378)
