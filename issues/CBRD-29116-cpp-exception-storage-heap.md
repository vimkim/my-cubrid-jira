# [storage][heap] heap scan cache, 복구 postpone, attrinfo 변환 경로에서 할당 실패가 C++ 예외로 새어 나가지 않게 한다

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 heap Sub-task 다. heap 의 5곳에서 할당 실패가 페이지 fix, 커밋/재시작 복구, C 에러코드 경계를 넘어 예외로 새어 나간다. 이 5곳이 메모리 부족 시 에러코드로 끝나게 한다.

## Issue Triage

**이슈 수행 목적**: heap 레코드 조회, 커밋과 재시작 시 run-postpone, locator 와 serial 의 레코드 변환이 메모리 부족을 만나면 서버 abort 없이 `ER_OUT_OF_VIRTUAL_MEMORY` 로 끝나게 한다.

**이슈 수행 이유**: 서버에는 빠져나온 C++ 예외를 받는 상위 처리가 없다(CBRD-29093). 그런데 heap 의 다음 경로는 페이지를 fix 한 채로 할당하거나, 복구 중에 할당하거나, catch 없이 C 함수로 예외를 넘긴다. 공통 변환 helper 는 CBRD-29094 에서 마련한다.

**영향**: 메모리 부족이 생기면 서버가 abort 하고 모든 세션이 끊긴다. run-postpone 경로에서 abort 가 나면 커밋이나 재시작 복구가 도중에 멈춘다. 메모리 부족이 아닌 정상 상황의 동작은 바뀌지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 각 항목의 처리 후보는 Description 에 적었다.

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 storage Sub-task 중 heap 경로를 맡는다. 라인은 develop `b5d51de261` 기준이다. 공통 helper(`cubmem::catch_alloc_error`, `cubmem::new_nothrow`)는 CBRD-29094 에서 추가하므로, 이 Sub-task 는 CBRD-29094 반영 뒤에 진행한다.

### 대상

| # | 모듈 | 대상 함수 | 소스 위치 | 근거 |
|---|---|---|---|---|
| 1 | heap | `heap_scancache::alloc_area` | `heap_file.c:37351-37374` (호출 8965, 8985, 29376, 36509 등) | COPY 조회에서 첫 읽기 때 영역을 할당한다. 이때 페이지가 이미 fix 되어 있다. `single_block_allocator` 생성자의 `std::function (std::bind)` 가 throw 할 수 있고, `new` 의 NULL 은 검사하지 않는다. |
| 1b | heap (file tracker 경유) | `heap_get_class_record` ← `file_is_valid_heap_file` | `file_manager.c:11694-11705` (호출 11839, 12021) | `cleanfiledb` 의 tracker 순회가 tracker 페이지를 래치한 채 class 레코드를 PEEK 로 읽는다. REC_RELOCATION/REC_BIGONE 이면 1번과 같은 scan cache 영역 할당이 일어난다. SERVER_MODE 에서는 `db_private_alloc` 결과를 `assert` 로만 검사하고, SA_MODE 에서는 throw 가 래치를 쥔 순회를 지나간다(PR #9305 리뷰 M3). |
| 2 | heap 복구 | `heap_unpack_append_pages_log_data` | `heap_file.c:37723, 37730` (호출 37767, 37971) | `std::vector<VPID>` 의 `reserve` 와 `push_back` 이다. 커밋 run-postpone 과 재시작 복구의 `heap_rv_postpone_*` 에서 호출된다. |
| 3 | heap | `heap_scancache_start_modify` | `heap_file.c:8074-8080` | 기존 객체를 delete 한 뒤 바로 `new` 한다. NULL 을 검사하지 않고, 포인터를 NULL 로 바꾸지도 않는다. `std::map` 삽입이 throw 하면 classrepr cache 가 해제되지 않는다(8065 에서 얻고 8084 에서 해제). |
| 4 | heap | `heap_attrinfo_transform_to_disk`, `_except_lobfile`, `_keep_form` | `heap_file.c:17392, 17413, 17432` | bad_alloc catch 는 `heap_attrinfo_prepare_record_internal` (17282) 에만 있다. 이 공개 래퍼 3개는 보호받지 못한다. 호출자: `locator_sr.c:11169, 11173`, `serial.c:1866, 2437, 2763`. |
| 5 | heap OOS | `heap_attrinfo_insert_to_oos` → `entry::pair_oos_oids` | `heap_file.c:17263`, `thread_entry.hpp:394-398` | 최근 추가된 경로다. OOS chain 을 기록하고 로그를 남긴 뒤, try 밖에서 `vector::resize` 를 호출한다. 4번 래퍼로 들어오면 예외가 빠져나가고 `heap_attrinfo_free_oos_payloads` 를 건너뛴다. `locator_sr.c:7825, 18526, 18880` 의 다른 호출자는 아직 확인하지 않았다. |

### 처리 후보 (ANALYSIS 에서 확정)

- **1, 1b:** `heap_scancache_start` 에서 영역을 미리 할당한다. 또는 `alloc_area` 가 에러코드를 반환하게 한다(호출자는 이미 int 를 검사한다).
- **2:** 할당을 없애고 `recv->data` 에서 VPID 를 바로 읽는다.
- **3:** delete 직후 포인터를 NULL 로 바꾸고, `new_nothrow` 를 쓰고, `std::map` 삽입을 catch 한다.
- **4:** catch 를 `heap_attrinfo_transform_to_disk_internal` 로 옮긴다.
- **5:** `pair_oos_oids` 를 try 안으로 옮기거나 미리 reserve 한다.

### Acceptance Criteria

- 위 5곳에서 할당이 실패하면 서버가 abort 하지 않고 `ER_OUT_OF_VIRTUAL_MEMORY` 를 반환한다. fix 한 페이지와 classrepr cache 는 해제된다.
- 2번 복구 경로는 할당하지 않거나, 실패해도 복구를 계속할 수 있다.
- 처리한 경계마다 장애 주입 테스트가 있다.
- CUBRID GitHub Actions CI 가 통과한다.
