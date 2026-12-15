# [OOS] [Survey] `oos_read` PEEK 모드 비채택 근거 정리

**한 줄 요약**: 초기 OOS TODO([CBRD-26517](https://jira.cubrid.org/browse/CBRD-26517))에 있던 `oos_read` PEEK 모드 제안을 규범 명세([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) §5)와 `develop` 코드 기준으로 재검토한 결과, multi-chunk 구조·single-page-hold 데드락 안전성·압축/역직렬화 비용 때문에 비채택으로 정리하고 기록으로 남긴다.

## Issue Triage

**이슈 수행 목적**: OOS 페이지 래치를 잡은 채 `DB_VALUE` 를 생성하는 `oos_read` PEEK 모드를 채택하지 않기로 한 설계 판단과 근거를 [CBRD-28508](https://jira.cubrid.org/browse/CBRD-28508) 하위 조사 기록으로 남긴다.

**이슈 수행 이유**: 초기 메모([CBRD-26517](https://jira.cubrid.org/browse/CBRD-26517) 항목 D)와 `src/storage/heap_file.c:13262` 의 TODO 주석(`TODO: revisit when dbvalue supports zero-copy to OOS and a PEEK mode lands.`)에 PEEK 모드 아이디어가 남아 있으나, OOS 규범 명세([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) §5)는 PEEK 모드를 요구사항에서 제외했다. 비채택 이유를 별도 이슈로 남기지 않으면 이후 성능 작업에서 같은 제안을 반복 검토하게 된다.

**영향**: 별도 코드 수정은 필요 없다. OOS 읽기 API 의 메모리 할당 불편은 [CBRD-26741](https://jira.cubrid.org/browse/CBRD-26741) 로 해소되었고, 실제 측정된 OOS 값 읽기 CPU 비용(추가 복사·할당) 절감은 [CBRD-28064](https://jira.cubrid.org/browse/CBRD-28064) 에서 페이지 래치를 유지하지 않는 안전한 방식으로 계속 추적한다.

**이슈 수행 방안**: 비채택 근거 정리가 목적이므로 신규 구현 없이 본 조사 기록만 남기고 `Won't Do` 로 종결한다.

---

## AI-Generated Context

> 아래는 `CUBRID/cubrid` `origin/develop` (`0e61c6cdb8`) 소스와 OOS 규범 명세([CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315))를 확인해 정리한 비채택 근거다.

## Description

### 초기 제안 배경 ([CBRD-26517](https://jira.cubrid.org/browse/CBRD-26517) 항목 D)

초기 `oos_read()` 는 내부에서 매번 `RECDES` 버퍼를 할당해 반환(COPY)했기 때문에, 호출자가 매번 해제해야 하고 `heap_attrvalue_transform_to_dbvalue()` 에서 OOS 임시 버퍼 수명을 지키기 위해 `copy_raw` (`is_oos`) 경로로 다시 복사해야 하는 비용과 번거로움이 있었다. 이를 피하기 위해 `oos_read` 에 PEEK 모드를 도입하자는 아이디어가 기록되어 있었다.

### 비채택 근거 (4가지)

1. **Multi-chunk OOS 값은 물리적으로 PEEK 불가**: `oos_get_max_chunk_size_within_page()` (`src/storage/oos_file.cpp:4962-4968`)를 초과하는 값은 여러 OOS 페이지의 청크 체인으로 나뉘어 저장된다. 청크마다 32B `OOS_RECORD_HEADER` 가 붙고 페이지가 불연속이므로, 단일 페이지 슬롯을 가리키는 PEEK 포인터로 연속 `DB_VALUE` 를 표현할 수 없다.
2. **Single-page-hold 불변식 위반과 데드락·버퍼 고정 위험**: OOS 페이지 READ latch 를 `DB_VALUE` 가 소비되는 동안까지 계속 쥐고 있으면, 한 행의 여러 OOS 컬럼을 읽거나 스캔 도중 서브쿼리·조인·정렬이 끼어들 때 여러 OOS/heap 페이지를 동시에 보유하게 된다. 이는 [CBRD-26759](https://jira.cubrid.org/browse/CBRD-26759) 가 확립한 single-page-hold 불변식(OOS 페이지 버퍼 레이어 데드락-free)을 깨뜨리며, 스캔 중 페이지 래치를 오래 쥐어 생기는 dead-latch([CBRD-28426](https://jira.cubrid.org/browse/CBRD-28426))와 버퍼 풀 고갈 위험을 키운다.
3. **압축·역직렬화 타입에서는 어차피 zero-copy 불가**: `src/object/object_primitive.c:10926` 의 `mr_readval_string_internal()` 은 `if (copy || (compressed_size > 0))` 조건으로 동작한다. `OR_MINIMUM_STRING_LENGTH_FOR_COMPRESSION` (255B) 이상으로 LZ4 압축된 `VARCHAR`/`CHAR` 값은 `copy=false` 여도 압축 해제를 위해 별도 버퍼 할당과 복사가 반드시 필요하다. `JSON`, 컬렉션, LOB locator 역시 역직렬화 과정에서 별도 메모리를 사용한다. OOS 대상은 대부분 큰 값이므로 PEEK 가 실제로 zero-copy 를 달성할 수 있는 대상이 비압축 단일 청크 일부(`VARBIT` 등)로 제한된다.
4. **더 안전한 대안으로 원래 목적 달성·추적 중**:
   - 내부 `malloc`/`free` 와 `OOS_RECDES` 분리 문제는 [CBRD-26741](https://jira.cubrid.org/browse/CBRD-26741)(`Closed (Fixed)`)에서 `oos_buffer` (caller-owned span API, `src/storage/oos_file.hpp`)와 `heap_attrvalue_read_oos()` 의 1페이지 스택 스크래치 버퍼(`src/storage/heap_file.c:13250-13269`) 도입으로 이미 해결되었다.
   - 실제 프로파일에서 관측된 OOS 값 읽기 CPU 비용(2차 복사·동적 할당)은 [CBRD-28064](https://jira.cubrid.org/browse/CBRD-28064)(`Develop`)에서 OOS 페이지 unfix 를 `oos_read()` 안에 유지한 채 단일 복사(버퍼 소유권 이전) 및 scan 단위 버퍼 재사용으로 줄이는 방향으로 추적 중이다.

### 관련 이슈

- 상위: [CBRD-28508](https://jira.cubrid.org/browse/CBRD-28508) (`[OOS] [EPIC] TODO 2 - 성능 최적화 및 기능 고도화`)
- 유래: [CBRD-26517](https://jira.cubrid.org/browse/CBRD-26517) (항목 D)
- 규범 명세: [CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315) (§5 Deferred Capabilities and Proposals)
- 관련 해결·진행 이슈: [CBRD-26741](https://jira.cubrid.org/browse/CBRD-26741), [CBRD-26759](https://jira.cubrid.org/browse/CBRD-26759), [CBRD-28064](https://jira.cubrid.org/browse/CBRD-28064), [CBRD-28426](https://jira.cubrid.org/browse/CBRD-28426)
