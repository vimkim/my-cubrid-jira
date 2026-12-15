# [OOS] 초기 기능 및 성능 TODO 전수 정리 및 종결 기록

**한 줄 요약**: 초기 OOS TODO 메모([CBRD-26517](https://jira.cubrid.org/browse/CBRD-26517))의 17개 항목을 `develop`(`guava`) 코드와 live JIRA 이슈 및 OOS 규범 명세([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315)) 기준으로 전수 대조해, 구현 완료 10건·별도 이슈 추적 및 설계 종결 7건(비채택 기록 2건 [CBRD-28914](https://jira.cubrid.org/browse/CBRD-28914)·[CBRD-28915](https://jira.cubrid.org/browse/CBRD-28915) 포함)으로 정리하고 본 이슈를 종결한다.

## Issue Triage

**이슈 수행 목적**: `CBRD-26517` 에 기록된 초기 OOS 버그·최적화·코드 정리·마일스톤·설계 논의 17개 항목의 현재 처리 상태를 근거와 함께 확정해, 더 이상 단일 기록용 TODO 이슈를 열어 두지 않고 종결할 수 있게 한다.

**이슈 수행 이유**: 2026-01-26 작성 이후 OOS 본체(`PR #7990`), 후속 안정화·성능 이슈, `CHAR` 가변화, CDC/flashback, 4GB Internal LOB 등이 순차 반영되거나 별도 EPIC([CBRD-26978](https://jira.cubrid.org/browse/CBRD-26978) TODO 1, [CBRD-28508](https://jira.cubrid.org/browse/CBRD-28508) TODO 2)으로 이관되었으나, `CBRD-26517` 본문이 초기 메모 상태 그대로 `Open` 으로 남아 있었다.

**영향**: 해결 여부와 후속 담당 이슈가 불분명한 채 `Open` 상태로 남아 있으면 이미 완료되었거나 다른 이슈로 관리 중인 작업이 중복 검토될 수 있다. 모든 17개 항목이 구현 완료 또는 별도 이슈로 정리되었으므로 `CBRD-26517` 을 종결해도 누락되는 작업이 없다.

**이슈 수행 방안**: 아래 AI-Generated Context의 2026-12-15 전수 대조 결과와 비채택 기록 분리([CBRD-28914](https://jira.cubrid.org/browse/CBRD-28914), [CBRD-28915](https://jira.cubrid.org/browse/CBRD-28915))를 근거로 `CBRD-26517` 을 종결한다.

---

## AI-Generated Context

> 아래는 `CUBRID/cubrid` `origin/develop` (`0e61c6cdb8`), live JIRA 상태(2026-12-15 기준), OOS 규범 명세 미러([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315), `OOS-CONTEXT.md` 2026-11-30 개정판)를 직접 대조해 정리한 감사 결과다.

## Description

### 점검 기준 및 요약

- **코드 기준**: `CUBRID/cubrid` `origin/develop` `0e61c6cdb8` (주요 반영 커밋: PR #7990 `68a9c7766f`, PR #8913 `38c177dcbc`, PR #8956 `079b934f5f`, PR #7326 `a9fca90020`)
- **문서 및 명세 기준**: [CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) (`OOS-CONTEXT.md` 및 `OOS-ADR-0001`~`0011`)
- **이슈 기준**: 2026-12-15 조회 기준 live JIRA 상태

| 분류 | 건수 | 내용 |
|---|---|---|
| 구현 완료 | 10건 | `develop` 에 코드 반영 완료(또는 전제 해소 후 대체 TC까지 완료) |
| 별도 이슈 추적·설계 종결 | 7건 | 별도 JIRA 이슈에서 추적 중이거나 조사·비채택 기록([CBRD-28914](https://jira.cubrid.org/browse/CBRD-28914)·[CBRD-28915](https://jira.cubrid.org/browse/CBRD-28915) 포함)으로 방향 확정 |
| **합계** | **17건** | **미추적·미해결 방치 항목 0건** |

---

### 1. 버그 / 이슈 (5건)

| # | 원문 항목 | 판정 | 추적 이슈 및 코드 근거 |
|---|---|---|---|
| 1 | `unloaddb` 성능 저하 (`heap_next` 마다 `heap_attrinfo_start` 호출) | 구현 완료 | [CBRD-26458](https://jira.cubrid.org/browse/CBRD-26458) (`Resolved (Fixed)`)에서 문제 식별 후, [CBRD-26729](https://jira.cubrid.org/browse/CBRD-26729) (`Closed (Fixed)`)로 `attr_info` 경로를 제거하고 VOT 기반 직접 재조립으로 전환했다. 이어 [CBRD-26847](https://jira.cubrid.org/browse/CBRD-26847) 및 [CBRD-27029](https://jira.cubrid.org/browse/CBRD-27029) (`Closed (Fixed)`, `OOS-ADR-0003`)로 opt-in Expand 계약을 확정해 PR #7990(`68a9c7766f`)으로 `develop` 에 반영했다. (`xlocator_fetch_all` 추가 분석 메모는 [CBRD-26948](https://jira.cubrid.org/browse/CBRD-26948) `Resolved (Won't Fix)` 로 정리되었다.) |
| 2 | `update` 수행 시 `oos_read` 3회 중복 호출 | 구현 완료 | [CBRD-26516](https://jira.cubrid.org/browse/CBRD-26516) (`Resolved (By Design)`)에서 보고된 뒤, [CBRD-26847](https://jira.cubrid.org/browse/CBRD-26847) 및 [CBRD-27029](https://jira.cubrid.org/browse/CBRD-27029) (`Closed (Fixed)`, `OOS-ADR-0003`)에서 `HEAP_RECDES_CONSUME_RAW_BYTES` 와 일반 attribute-layer fetch 를 분리해 `develop` 에 반영했다. |
| 3 | CDC / flashback 시 `recdes` 의 OOS OID 를 값으로 교체 | 구현 완료 | [CBRD-26939](https://jira.cubrid.org/browse/CBRD-26939) (`Resolved (Fixed)`, Fix Version `guava`, 2026-12-11)가 `origin/develop` `38c177dcbc` (PR #8913)로 병합되었다. supplemental log 에 `LOG_SUPPLEMENT_OOS_REF` 와 `LOG_SUPPLEMENT_OOS_COPY` 를 기록하고 `cdc_make_dml_loginfo()` 및 `src/transaction/flashback.c` 에서 로그 기반으로 OOS 값을 복원·치환한다. |
| 4 | `locator_add_or_remove_index` 에서 불필요한 OOS replication log 생성 및 PK/RK 추출 리팩토링 | OOS 가드 구현 + 일반 리팩토링 별도 추적 중 | OOS 쪽은 `src/transaction/locator_sr.c` 의 `locator_add_or_remove_index_internal()` 에서 `is_insert && heap_recdes_contains_oos (recdes)` 및 `!replicated && or_is_replication_candidate_key (index) && repl_on` 일 때만 OOS 복제 로그를 생성하도록 가드되었다. RK 확정·복제 로그 리팩토링 본체는 [CBRD-26096](https://jira.cubrid.org/browse/CBRD-26096) (`[EPIC] HA 복제 시 PK 제약사항 제거`, `Handover`, TODO #3, `locator_sr.c` 주석 명시)에서 추적 중이다. |
| 5 | `RECDES` length 4바이트(2GB 제한) → 8바이트(16EB) 확장 검토 | 설계 결정 종결 + 실제 요구사항 별도 해결·추적 중 | 4GB Internal LOB 요구는 [CBRD-26780](https://jira.cubrid.org/browse/CBRD-26780) (`Resolved (Fixed)`, Fix Version `guava`, 2026-12-15)에서 `int64` 전환 대신 32-bit `RECDES`·WAL·wire 체계를 유지한 채 heap locator 와 OOS 세그먼트 STREAM 방식으로 해결되었다. VARCHAR 2GB 초과 `int` 오버플로는 [CBRD-26811](https://jira.cubrid.org/browse/CBRD-26811) (`Confirmed`, `int -> uint32_t`)에서 별도 추적 중이다. heap inline stub 의 `full_length` 는 8B(`DB_BIGINT`, [CBRD-26630](https://jira.cubrid.org/browse/CBRD-26630) `Closed (Fixed)`)이며 `OOS_RECORD_HEADER::total_data_length` (`src/storage/oos_file.hpp`)와 `oos_insert_many()` 상한(`INT_MAX`, `src/storage/oos_file.cpp`)은 4B `int` 를 유지한다. (참고: [CBRD-28006](https://jira.cubrid.org/browse/CBRD-28006) `[OOS] LOB을 위한 record header 수정` 이 `CBRD-28508` 하위 `Open` 빈 이슈로 존재한다.) |

---

### 2. 최적화 아이디어 (5건: A, B, C, E, D)

| # | 원문 항목 | 판정 | 추적 이슈 및 코드 근거 |
|---|---|---|---|
| 6 | A. `update` 시 불변 컬럼에 대해 OOS OID 재사용 | 구현 완료 | [CBRD-27230](https://jira.cubrid.org/browse/CBRD-27230) (`Resolved (Fixed)`, `develop` 반영)과 파티션 테이블 후속 [CBRD-28614](https://jira.cubrid.org/browse/CBRD-28614) (`Resolved (Fixed)`, `079b934f5f`)로 `heap_attrinfo_plan_reused_oos_stubs()` 및 `RVOOS_NOTIFY_VACUUM` 기반 체인 재사용이 구현되었다. (초기 [CBRD-26516](https://jira.cubrid.org/browse/CBRD-26516) 제안은 `CBRD-27230` 승인 설계로 대체되었다.) |
| 7 | B. `oos_insert` 시점을 `attrinfo_force` 로 지연 (희수님 아이디어) + LSA queue 대안 | 대안 구현 완료 + 지연 시점 평가 별도 추적 중 | 원문에 적힌 대안(`oos_insert_lsa_queue` 에 LSA 를 쌓아 replication 로그를 생성하는 방식)은 `src/transaction/log_impl.h`, `src/storage/oos_file.cpp`, `src/transaction/replication.c` 에 구현 완료되었다. OOS 분리 시점 자체를 heap 쓰기 직전으로 지연하는 구조 평가는 [CBRD-27725](https://jira.cubrid.org/browse/CBRD-27725) (`OOS 분리 시점 지연 방식의 적용 가능성과 비용 평가`, `CBRD-28508` 하위, `Open`)에서 별도 추적 중이다. |
| 8 | C. 여러 `oos_insert()` 수행 시 `pgbuf_fix` 최소화 | 구현 완료 | [CBRD-27006](https://jira.cubrid.org/browse/CBRD-27006) (`Closed (Fixed)`, `develop` 반영)에서 `oos_insert_many()` / `oos_insert_single_page_batch()` (`src/storage/oos_file.cpp`) 및 `oos_read_many()` 로 페이지 단위 일괄 fix 가 구현되었다. (`spage_insert_multiple()` 제안인 [CBRD-26383](https://jira.cubrid.org/browse/CBRD-26383) 은 `Closed (Won't Do)` 로 종결되었다.) |
| 9 | E. OOS page fix 순서 보장을 통한 Deadlock 방지 | 조사 완료 (현재 불필요로 종결) | [CBRD-26759](https://jira.cubrid.org/browse/CBRD-26759) (`Resolved (Won't Fix)`)에서 전수 `pgbuf_fix` audit 을 완료했다. 현재 OOS 모듈은 모든 경로에서 single-page-hold invariant 를 지켜 OOS 페이지 버퍼 데드락이 발생하지 않으며, 향후 다중 페이지 동시 hold 최적화를 도입할 때만 VPID 오름차순 ordered fix 를 선결 조건으로 적용하기로 정리되었다([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) §5). |
| 10 | D. `oos_read` PEEK 모드 구현 (`is_oos` 제거, `oos_recdes` 분리) | API 정리 완료 + 복사 비용 절감 별도 추적 중 (순수 PEEK 는 비채택 종결) | 내부 `malloc`/`free` 와 `OOS_RECDES` 분리는 [CBRD-26741](https://jira.cubrid.org/browse/CBRD-26741) (`Closed (Fixed)`, `oos_buffer` caller-owned span API, `src/storage/oos_file.hpp`)에서 해결했고, `heap_attrvalue_transform_to_dbvalue()` 의 `is_oos` 인자는 `copy_raw` 로 정리되었다(`src/storage/heap_file.c`). OOS 값 읽기의 중복 복사·할당 CPU 비용 절감은 [CBRD-28064](https://jira.cubrid.org/browse/CBRD-28064) (`[OOS] [TODO] OOS 값 읽기의 값당 CPU 비용 감소`, `CBRD-26978` 하위, `Develop`)에서 추적 중이다. OOS 페이지 래치를 잡은 채 `DB_VALUE` 를 생성하는 순수 PEEK 모드 자체는 OOS 규범 명세([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) §5)와 [CBRD-28914](https://jira.cubrid.org/browse/CBRD-28914) (`Resolved (Won't Do)`)에 비채택 근거를 정리하고 종결했다. |

---

### 3. 코드 정리 (1건)

| # | 원문 항목 | 판정 | 추적 이슈 및 코드 근거 |
|---|---|---|---|
| 11 | `PAGE_OOS` type enum 에 `static_assert` 추가 | 구현 완료 | `src/storage/page_buffer.c` 에 `static_assert (... && (int) PERF_PAGE_OOS == (int) PAGE_OOS && ..., "PERF_PAGE_TYPE must mirror PAGE_TYPE")` 가 구현되어 PR #7990(`68a9c7766f`)으로 `develop` 에 반영되었다. |

---

### 4. 마일스톤 (2건)

| # | 원문 항목 | 판정 | 추적 이슈 및 코드 근거 |
|---|---|---|---|
| 12 | M1: `oos_delete` 구현 제약 (`page_ptr`, `slotid` 인자) | 구현 완료 | [CBRD-26609](https://jira.cubrid.org/browse/CBRD-26609) (`Closed (Fixed)`), [CBRD-26950](https://jira.cubrid.org/browse/CBRD-26950) (`Closed (Fixed)`, identity stamp), [CBRD-27781](https://jira.cubrid.org/browse/CBRD-27781) (`Resolved (Fixed)`, `OOS-ADR-0008` redo-only reclaimer)로 `oos_delete()` (`src/storage/oos_file.cpp`) 및 복구 경로가 완성되었다. |
| 13 | M2: OOS Replication Log | 구현 완료 | [CBRD-26463](https://jira.cubrid.org/browse/CBRD-26463), [CBRD-26521](https://jira.cubrid.org/browse/CBRD-26521), [CBRD-26569](https://jira.cubrid.org/browse/CBRD-26569), [CBRD-26628](https://jira.cubrid.org/browse/CBRD-26628), [CBRD-26867](https://jira.cubrid.org/browse/CBRD-26867) (`Closed (Fixed)`) 및 [CBRD-27230](https://jira.cubrid.org/browse/CBRD-27230), [CBRD-27800](https://jira.cubrid.org/browse/CBRD-27800), [CBRD-27801](https://jira.cubrid.org/browse/CBRD-27801), [CBRD-28560](https://jira.cubrid.org/browse/CBRD-28560) (`Resolved (Fixed)`)으로 구현과 HA 복제 안정화가 완료되었다. |

---

### 5. 설계 논의 (26/3/5 피드백, 4건)

| # | 원문 항목 | 판정 | 추적 이슈 및 코드 근거 |
|---|---|---|---|
| 14 | OOS 컬럼 저장 방식 (여러 OOS 컬럼을 하나로 합쳐 저장 vs 개별 저장) | 설계 확정 + 대안 비교 별도 추적 중 | 11.5 규범 명세는 속성별 개별 값 체인 저장으로 확정되었다([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) §5). 대안 저장 구조(OOS·Sidecar·Inner Table) 비교는 [CBRD-28077](https://jira.cubrid.org/browse/CBRD-28077) (`CBRD-28508` 하위, `Open`), 다중 컬럼 읽기 지역성은 [CBRD-27006](https://jira.cubrid.org/browse/CBRD-27006) (`Closed (Fixed)`) 및 [CBRD-27791](https://jira.cubrid.org/browse/CBRD-27791) (`CBRD-28508` 하위, `Open`)에서 추적 중이다. |
| 15 | OOS page latch 경합 해결 (예찬님 방안: page 4~64등분 atomic latch, keep) | 비채택 종결 (별도 기록 분리) | 작성 당시부터 "현재는 keep, 추후 latch 병목이 심할 경우 고려"로 보류되었고 규범 명세([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) §5)에도 비규범 보류 제안으로 기록되었다. slotted page 전역 상태·페이지 단위 `PGBUF_BCB`/LSA/`identity_stamp` 계약과의 충돌 및 상위 계층 회피 근거를 [CBRD-28915](https://jira.cubrid.org/browse/CBRD-28915) (`Resolved (Won't Do)`)로 분리해 종결했다. 실제 관측된 동시 INSERT 경합은 [CBRD-27827](https://jira.cubrid.org/browse/CBRD-27827) (파일 헤더 경합, `Resolved (Fixed)`), [CBRD-28378](https://jira.cubrid.org/browse/CBRD-28378) (빈 페이지 버퍼 경합, `Resolved (Fixed)`), [CBRD-28278](https://jira.cubrid.org/browse/CBRD-28278) (heap header WRITE latch 경합, `Develop`)에서 별도 해결·추적 중이다. |
| 16 | OVF + OOS 동시 발생 TC 작성 (`char` 16K 초과 + `varchar` 512B 초과) | 전제 해소 + 대체 TC 작성 완료 | [CBRD-26956](https://jira.cubrid.org/browse/CBRD-26956) 으로 `CHAR` 가 가변 길이(OOS 대상)로 전환되었고, [CBRD-26937](https://jira.cubrid.org/browse/CBRD-26937) 및 [CBRD-27259](https://jira.cubrid.org/browse/CBRD-27259) (`Closed (Fixed)`)로 OOS 와 `REC_BIGONE` 공존을 금지(`ER_HEAP_OOS_OVERPASS_MAXOBJ_SIZE` 거부)하도록 스펙이 확정되었다. 대체 bigone 거부 TC 는 [CBRD-26659](https://jira.cubrid.org/browse/CBRD-26659) (`Closed (Fixed)`)의 `oos_record_boundaries`, `cbrd_26659_cs`, `cbrd_26659_unfill` 시나리오로 작성 완료되었다. |
| 17 | `char` 타입 자체를 OOS 로 전송하는 방안 검토 | 구현 완료 | [CBRD-26956](https://jira.cubrid.org/browse/CBRD-26956) (`Closed (Fixed)`, `a9fca90020`, Fix Version `guava`)에서 `tp_Char` 의 `variable_p` 가 `1` 로 전환되어 `CHAR` 컬럼이 일반 가변 길이 컬럼과 동일하게 OOS 대상에 포함되었다([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) §1). |

---

### 별도 분리 종결 기록 및 참고

1. **`oos_read` 순수 PEEK 모드 (항목 10)**: [CBRD-28508](https://jira.cubrid.org/browse/CBRD-28508) 하위 [CBRD-28914](https://jira.cubrid.org/browse/CBRD-28914) (`Resolved (Won't Do)`)로 비채택 근거(multi-chunk 불가, single-page-hold 불변식, 압축·역직렬화 복사 필수, [CBRD-26741](https://jira.cubrid.org/browse/CBRD-26741)·[CBRD-28064](https://jira.cubrid.org/browse/CBRD-28064) 대안)를 분리 기록하고 종결했다.
2. **OOS page 4~64등분 atomic latch (항목 15)**: [CBRD-28508](https://jira.cubrid.org/browse/CBRD-28508) 하위 [CBRD-28915](https://jira.cubrid.org/browse/CBRD-28915) (`Resolved (Won't Do)`)로 비채택 근거(slotted page 전역 상태, 고정 분할의 큰 값 단편화, `PGBUF_BCB`·LSA·`identity_stamp` 페이지 단위 계약 충돌, [CBRD-26425](https://jira.cubrid.org/browse/CBRD-26425)·[CBRD-27006](https://jira.cubrid.org/browse/CBRD-27006)·[CBRD-27827](https://jira.cubrid.org/browse/CBRD-27827)·[CBRD-28378](https://jira.cubrid.org/browse/CBRD-28378)·[CBRD-28278](https://jira.cubrid.org/browse/CBRD-28278) 대응)를 분리 기록하고 종결했다.
3. **참고 ([CBRD-28006](https://jira.cubrid.org/browse/CBRD-28006))**: `[OOS] LOB을 위한 record header 수정` 이 [CBRD-28508](https://jira.cubrid.org/browse/CBRD-28508) 하위 `Open` 빈 본문 이슈로 남아 있다. 본 TODO 5번의 `CBRD-26780` 설계 종결과 별도로 해당 빈 이슈의 유지·정리 여부는 별도 확인이 필요하다.
