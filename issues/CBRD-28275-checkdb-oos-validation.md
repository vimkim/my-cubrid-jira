# [OOS] checkdb가 heap 행의 OOS 참조와 FILE_OOS chain의 정합성을 검사하지 않는다

**한 줄 요약**: [PR #7990](https://github.com/CUBRID/cubrid/pull/7990)(OOS 도입) 최종 리뷰에서 `checkdb`에 OOS 검사가 없다는 점이 지적되어 만든 후속 이슈다. heap 행의 OOS 참조가 실제로 살아 있는 올바른 chain을 가리키는지, 아무 행도 참조하지 않는 chain이 남아 있는지를 `checkdb`가 찾을 수 있게 하는 것을 다룬다.

## Issue Triage

**이슈 수행 목적**: 운영자와 QA가 `checkdb`로 OOS 손상과 누수를 질의 전에 찾을 수 있게 한다. 대상은 끊어지거나 다른 데이터에 재사용된 chain을 가리키는 행, 길이가 맞지 않는 행, 아무도 참조하지 않는 chain이다. 찾은 문제는 클래스와 OID로 보고한다.

**이슈 수행 이유**: PR #7990 이후 큰 행(16K 페이지에서 약 4KB 초과)은 사용자가 지정하지 않아도 가변 길이 컬럼 값 일부를 별도 OOS 파일에 저장한다. 그런데 `checkdb`의 heap 검사(`heap_check_all_heaps` 계열)는 페이지 연결, relocation 쌍, MVCC 헤더만 보고 OOS 참조는 보지 않는다. OOS 파일에 대한 검사는 [CBRD-27038](https://jira.cubrid.org/browse/CBRD-27038)에서 추가된 파일 할당 검사뿐이다. 이 검사는 OOS 파일의 페이지가 제대로 할당되었는지만 보고, 행과 chain이 서로 맞는지는 보지 않는다. 리뷰에서는 OOS 행이 있는 DB에서 `checkdb`가 통과했고 OOS 관련 출력이 없었다고 보고했다. 그 실행 출력은 남아 있지 않다. 다만 아래 코드 확인으로 검사 경로가 없다는 점은 확인된다.

**영향**: OOS 손상은 질의가 그 행의 OOS 컬럼을 실제로 읽을 때에야 오류 -1396(`ER_HEAP_OOS_BAD_INLINE_HEADER`)이나 -1398(`ER_HEAP_OOS_CORRUPTED_RECORD`)로 드러난다. 참조되지 않는 chain(누수)은 오류 없이 공간만 차지한다. 실제 사례로 [CBRD-28035](https://jira.cubrid.org/browse/CBRD-28035)의 serial chain 누수와 [CBRD-27800](https://jira.cubrid.org/browse/CBRD-27800)의 HA slave OOS 값 손상이 있다. 두 사례 모두 지금 `checkdb`로는 찾을 수 없다. 운영자는 백업 전 점검이나 HA failover 전 점검에서 OOS 손상 여부를 확인할 수단이 없다. 실제 손상이 얼마나 자주 생기는지는 알 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

소스 경로와 줄 번호는 모두 `develop` 브랜치 `3d9a7b4ea8` 기준으로 확인했다. PR #7990은 `develop`에 `68a9c7766f`로 병합되었다. JIRA 분류는 현재 `Sub-task`(부모 [CBRD-26978](https://jira.cubrid.org/browse/CBRD-26978), OOS TODO epic)이다. 성격상 기능 개선(Improve Function)에 가깝다.

### OOS가 heap 행과 FILE_OOS를 잇는 방식

OOS(Out-of-row Overflow Storage)는 큰 가변 길이 컬럼 값을 heap 레코드 밖에 저장하는 기능이다. 행을 heap 페이지에 넣었을 때 너무 크면, 가장 큰 가변 컬럼부터 하나씩 OOS로 옮긴다. 기준은 heap 페이지 하나에 행이 최소 4개 들어가는 크기다(`heap_oos_inline_target_size`, `src/storage/heap_file.c:14267`). 16K 페이지에서는 약 4KB다. 컬럼에 `STORAGE FORCE_OUTLINE`을 지정하면 크기와 관계없이 OOS로 보낸다.

- **`FILE_OOS`**: 테이블마다 하나씩 생기는 OOS 전용 파일이다. heap 파일 헤더의 `oos_vfid`(`heap_file.c:213`)가 이 파일을 가리킨다. OOS 값이 처음 저장될 때 만들어진다(`heap_oos_find_vfid`, `heap_file.c:14638`).
- **chunk chain**: 값 하나가 OOS 페이지 하나에 들어가지 않으면 여러 조각(chunk)으로 나뉜다. 각 chunk는 `OOS_RECORD_HEADER`(`src/storage/oos_file.hpp:32`)를 앞에 두고, 다음 chunk의 OID와 자기 순번(`chunk_index`, 첫 chunk는 0), 값 전체 길이(`total_data_length`)를 기록한다. 첫 chunk를 head라고 한다.
- **inline stub**: heap 행에는 OOS로 옮긴 컬럼 자리에 24바이트 stub이 남는다. stub에는 head chunk의 OID 8바이트, 값 전체 길이 8바이트, identity stamp 8바이트가 들어간다(`OR_OOS_INLINE_SIZE`, `src/base/object_representation.h:528`). 가변 컬럼 offset table 항목의 `OR_VAR_BIT_OOS`(`object_representation.h:511`)가 그 컬럼이 stub임을 표시한다. 레코드 헤더의 `OR_RECORD_FLAG_HAS_OOS`(`src/base/object_representation_constants.h:174`)는 행에 stub이 하나라도 있음을 표시한다.
- **identity stamp**: chunk를 넣을 때 그 페이지의 LSA(로그 위치)를 기록한 값이다(`oos_record_header.identity_stamp`). head chunk의 stamp는 stub에도 복사된다. OOS slot은 chain이 지워진 뒤 다른 값에 재사용될 수 있다. 그래서 OID만으로는 "내가 만든 그 chain"인지 알 수 없다. stub의 stamp와 head chunk의 stamp가 같아야 같은 chain으로 본다([CBRD-26950](https://jira.cubrid.org/browse/CBRD-26950)). 이 보장은 로그를 남긴 연산에만 성립한다. 로그 없이 쓴 경우에는 stamp가 겹칠 수 있다(`oos_file.cpp:2860` 주석).

```text
heap 행 (REC_HOME / REC_NEWHOME)
  [헤더: HAS_OOS] ... [컬럼 c3: stub = head OID | 전체 길이 | identity stamp] ...
                                      |
                                      v
FILE_OOS:  head chunk (index 0, stamp S, next -> B) -> chunk B (index 1, next -> C) -> chunk C (index 2, next = NULL)
```

읽기 경로(`oos_read`, `oos_file.cpp:2943`)는 head chunk에서 stamp, `chunk_index == 0`, 전체 길이를 차례로 확인한다(`oos_check_head_header`, `oos_file.cpp:2860`). 이어지는 chunk에서는 순번과 전체 길이가 맞는지 확인한다(`oos_read_across_pages`, `oos_file.cpp:2805`). 하나라도 어긋나면 -1398을 낸다. stub 자체의 형식이 깨졌으면 stub을 해석하는 단계(`heap_oos_parse_inline_ref`, `src/storage/heap_oos.cpp:714`)에서 -1396을 낸다.

OOS가 있는 행은 `REC_BIGONE`(여러 페이지에 걸친 큰 레코드)이 되지 않는다. OOS로 옮긴 뒤에도 한 페이지에 들어가지 않으면 -1397로 거부한다(`heap_file.c:15589`). 따라서 stub을 가진 행은 `REC_HOME` 또는 `REC_NEWHOME`(relocation된 행의 실제 위치)에만 있다.

### chain이 회수되는 시점(vacuum과 postpone)

chain은 행이 바뀌거나 지워지는 순간 바로 지워지지 않는다. 그 사이에는 heap에서 아무도 가리키지 않는 chain이 정상적으로 존재할 수 있다. 검사 기준을 정할 때 이 점이 중요하다.

- **postpone**: 트랜잭션이 커밋한 뒤에 실행하도록 로그에 미뤄 둔 작업이다. 커밋 전에 abort하면 버려진다. 커밋 직후 서버가 죽으면 재시작 복구가 다시 실행한다.
- **MVCC DELETE**: 지운 행은 heap에 delete 표시만 남고, vacuum(더 이상 어떤 트랜잭션도 볼 수 없는 옛 버전을 치우는 백그라운드 작업)이 나중에 제거한다. vacuum은 행을 제거하는 시스템 연산 안에서 chain 회수를 `RVOOS_RECLAIM_POSTPONE`(`src/transaction/recovery.h:209`)으로 기록하고, 그 연산이 커밋된 뒤 chain을 지운다.
- **MVCC UPDATE**: heap slot은 새 버전으로 바뀌고, 옛 버전은 로그를 통해서만 찾아간다(MVCC 헤더의 `prev_version_lsa`). 새 버전이 더 이상 참조하지 않는 chain은 `RVOOS_UPDATE_DROP_POSTPONE`(`recovery.h:210`)으로 기록된다. 커밋 뒤 `RVOOS_NOTIFY_VACUUM`(`recovery.h:207`)이 남고, 옛 버전을 볼 수 있는 snapshot이 모두 사라진 뒤 vacuum이 chain을 지운다(`heap_oos_log_update_drop`, `heap_oos.cpp:1131`). 그 사이 옛 chain은 heap 어디에서도 참조되지 않지만 누수가 아니다.
- **non-MVCC 갱신과 삭제**(catalog 같은 MVCC를 쓰지 않는 클래스): 커밋 postpone으로 바로 회수한다(`heap_oos_delete_unreferenced`, `heap_oos.cpp:1102`).

### checkdb가 지금 검사하는 것과 빠진 것

`cubrid checkdb`는 옵션 없이 실행하면 `CHECKDB_ALL_CHECK_EXCEPT_PREV_LINK`를 쓴다(`src/executables/util_cs.c:774`, 플래그 정의 `src/base/server_interface.h:42`-`56`). 서버의 진입점은 `xboot_check_db_consistency`(`src/transaction/boot_sr.c:3788`)이고, 테이블을 지정하면 `xboot_checkdb_table`(`boot_sr.c:3662`)이 `heap_check_heap_file`을 부른다.

| 검사 단계 | 호출 위치 | 하는 일 | OOS 관련 범위 |
|---|---|---|---|
| file tracker 검사 | `file_tracker_check`(`src/storage/file_manager.c:12131`), 호출 `boot_sr.c:3856` | 모든 파일의 file table과 디스크 sector 할당이 맞는지 확인한다(`file_table_check`, `file_manager.c:7520`). | `FILE_OOS`도 대상이다. CBRD-27038 이후 online 검사에서는 소유 클래스 lock을 잡고 순회한다(`file_manager.c:10980`). 페이지 할당만 보고 chunk와 chain 내용은 보지 않는다. |
| heap 검사 | `heap_check_all_heaps`(`heap_file.c:17843`), 호출 `boot_sr.c:3869` | `FILE_HEAP` 파일만 순회한다. 페이지마다 `heap_chkreloc_next`(`heap_file.c:18413`)로 relocation 쌍과 vacuum 안 된 MVCC 헤더를 확인한다. | OOS stub을 해석하지 않는다. `heap_check_all_pages_by_heapchain`(`:17544`), `heap_check_all_pages_by_file_table`(`:17667`), `heap_check_all_pages`(`:17697`), `heap_check_heap_file`(`:17788`), `heap_chkreloc_start`(`:18224`), `heap_chkreloc_end`(`:18277`), `heap_chkreloc_print_notfound`(`:18363`) 어디에도 OOS 처리가 없다. |
| btree 검사 | `btree_check_all`(호출 `boot_sr.c:3893`), `locator_check_all_entries_of_all_btrees`(`src/transaction/locator_sr.c:13089`, 호출 `boot_sr.c:3917`) | 앞의 함수는 btree 구조를, 뒤의 함수는 인덱스 엔트리와 heap 행이 서로 맞는지를 확인한다. | 행과 인덱스를 대조할 때(`locator_check_btree_entries`, `locator_sr.c:11844`) 인덱스 컬럼만 attribute layer로 읽는다. 인덱스에 들어간 컬럼이 OOS면 그 값만 간접적으로 읽힌다. 인덱스가 없는 OOS 컬럼은 읽히지 않는다. |

`src/storage/oos_file.cpp`와 `src/storage/heap_oos.cpp`에도 `checkdb`가 부를 검사 함수가 없다. 정리하면 지금 `checkdb`는 아래를 확인하지 않는다.

1. stub이 가리키는 head chunk가 존재하고, stamp가 같고, head(`chunk_index == 0`)이며, 전체 길이가 stub과 같은지.
2. chain을 끝까지 따라갔을 때 순번과 전체 길이가 일관되고 중간에 끊기지 않는지.
3. `FILE_OOS`에 있는 chain 가운데 어떤 행도 참조하지 않는 것(누수)이 있는지.

### checkdb로 찾지 못하는 손상과 누수의 예

| 상황 | 지금 드러나는 시점과 결과 | 실제 사례 |
|---|---|---|
| stub의 head OID가 이미 지워진 chain을 가리킨다(페이지 해제, slot 비어 있음) | 그 컬럼을 읽을 때 -1398 | [CBRD-26950](https://jira.cubrid.org/browse/CBRD-26950)에서 고친 vacuum 결함처럼 회수 경로가 다른 행의 살아 있는 chain을 잘못 지운 경우 |
| head slot이 다른 값에 재사용되어 stamp가 다르다 | 읽을 때 -1398. stamp 검사 덕분에 남의 값을 돌려주지는 않는다. | 위 상태에서 비게 된 slot을 새 값이 차지한 경우 |
| chain은 있지만 길이나 순번이 stub과 맞지 않는다 | 읽을 때 -1398 | CBRD-27800: HA slave의 applylogdb가 record buffer를 재사용해, 다른 행의 heap record를 OOS 값으로 저장했다. master에서는 정상인 행을 slave에서 읽으면 -1398로 실패한다. `SHOW HEAP OOS`의 레코드 수는 두 노드가 같아서 행을 읽기 전에는 드러나지 않았다. |
| stub 자체가 깨졌다(필드 크기가 24바이트가 아니거나 형식이 틀림) | 읽을 때 -1396 | 직접 보고된 사례는 아직 없다. |
| 아무 행도 참조하지 않는 chain이 남는다 | 오류 없음. OOS 파일만 계속 커진다. | CBRD-28035: comment가 OOS로 나간 serial은 NEXT VALUE마다 `_db_serial` 행을 직접 덮어쓰면서 새 chain을 쓰고, 이전 chain은 회수하지 않는다. 4K 페이지 DB에서 NEXT VALUE 100회 뒤 OOS 레코드 100개가 쌓였다. |

오류 메시지는 `msg/en_US.utf8/cubrid.msg:1515`(-1396, "out-of-row storage record of object ... may be corrupted")와 `:1519`(-1398, "out-of-row storage record metadata is inconsistent or corrupted")에 있다. 오류 코드 정의는 `src/base/error_code.h:1802`, `:1806`이다.

### 코드 진입점 지도 (`develop` `3d9a7b4ea8`)

| 영역 | 위치 | 참고할 점 |
|---|---|---|
| checkdb 서버 진입점 | `xboot_check_db_consistency`(`boot_sr.c:3788`), `xboot_checkdb_table`(`boot_sr.c:3662`) | 새 검사 단계를 넣을 자리. 단계마다 `CHECKDB_*` 플래그로 켜고 끈다. |
| checkdb 플래그와 옵션 | `server_interface.h:42`-`56`, `checkdb`(`util_cs.c:700`) | 새 단계를 기본 검사에 넣을지, 별도 옵션으로 둘지에 따라 바뀐다. |
| heap 검사 | `heap_check_all_heaps`(`heap_file.c:17843`), `heap_check_heap_file`(`:17788`), `heap_chkreloc_next`(`:18413`) | 클래스별 heap 순회와 class lock 처리가 이미 있다. 레코드 종류별 분기(`REC_HOME`, `REC_NEWHOME`)가 stub을 볼 자리다. |
| heap 행의 stub 읽기 | `heap_recdes_contains_oos`(`heap_file.c:31045`), `heap_recdes_get_oos_refs`(`:31059`), `heap_oos_parse_inline_ref`(`heap_oos.cpp:714`) | 행 하나의 모든 stub을 chain 참조(head OID와 stamp)로 바꾼다. |
| chain 읽기와 검증 | `oos_read`(`oos_file.cpp:2943`, 선언 `oos_file.hpp:235`), `oos_check_head_header`(`oos_file.cpp:2860`), `oos_read_across_pages`(`:2805`) | 읽기 경로의 검증 규칙을 검사에 재사용할 수 있다. 값 전체를 버퍼로 복사하므로 그대로 쓰면 비용이 크다. |
| chain 구조 | `oos_record_header`(`oos_file.hpp:32`), `oos_chain_ref`(`oos_file.hpp:59`) | head 판별(`chunk_index`)과 연결(`next_chunk_oid`, `next_chunk_stamp`) 정보. |
| OOS 파일 통계 | `oos_get_stats_by_vfid`(`oos_file.cpp:4696`), `oos_stats_info`(`oos_file.hpp:289`) | `SHOW HEAP OOS`의 `Oos_num_recs`는 chain 수가 아니라 chunk 레코드 수다. 누수 판별에 그대로 쓸 수 없다. |
| chain 회수 | `oos_delete`(`oos_file.cpp:3808`), `heap_oos_delete_unreferenced`(`heap_oos.cpp:1102`), `heap_oos_log_update_drop`(`heap_oos.cpp:1131`), `RVOOS_*`(`recovery.h:207`-`210`) | 정상적으로 "참조 없는 chain"이 존재하는 구간을 정한다. |
| FILE_OOS 파일 검사 | `file_tracker_check`(`file_manager.c:12131`), `file_table_check`(`:7520`) | 파일 할당 수준 검사. 이 이슈의 범위와 겹치지 않는다. |

### ANALYSIS에서 확인할 것

- **vacuum 전 옛 버전**: DELETE된 행은 vacuum 전까지 heap에 남아 chain을 참조한다. 따라서 보이는 행만이 아니라 heap의 모든 slot을 참조로 세야 하는지 정한다. UPDATE의 옛 chain은 vacuum 전까지 heap에서 참조되지 않는다. 이 chain을 누수로 오판하지 않을 기준(예: 아직 처리되지 않은 `RVOOS_NOTIFY_VACUUM`을 아는 방법, 검사 시점의 vacuum 진행 상태)을 정한다.
- **처리 중인 postpone**: 커밋은 됐지만 postpone이 아직 끝나지 않은 chain(`RVOOS_RECLAIM_POSTPONE`, `RVOOS_UPDATE_DROP_POSTPONE`)을 어떻게 볼지 정한다. 서버 없이 실행하는 SA 모드(재시작 복구가 끝난 뒤)와 다른 트랜잭션이 동시에 도는 online 검사의 기준이 다를 수 있다. 회수가 실패해 남겨진 형식 오류 chain(`oos_file.hpp`의 reclaim intent 주석)을 보고할지도 정한다.
- **누수 판별 기준**: `Oos_num_recs`는 chunk 수이므로 head chunk(`chunk_index == 0`)만 세거나 chain을 따라가야 한다. 회수가 중간에 멈추면 tail부터 지워져 head가 남은 일부 chain이 생긴다(`oos_delete` 주석). 이 상태를 어떻게 분류할지 정한다. 로그 없이 쓴 chain은 stamp가 겹칠 수 있으므로 stamp만으로 판별해도 되는지 확인한다.
- **비용과 실행 방식**: 행마다 head chunk를 읽고 chain을 따라가는 비용, 누수 판별에 필요한 참조 집합의 메모리를 큰 테이블에서 추정한다. 그 결과로 기본 `checkdb`에 넣을지, 새 `CHECKDB_*` 플래그와 옵션으로 분리할지 정한다. online 검사에서는 CBRD-27038처럼 class lock으로 보호하는 방식을 따를지 확인한다.
- **보고 형식과 복구 범위**: 보고할 오류 코드(-1396, -1398 재사용 또는 새 코드)와 출력 형식을 정한다. `checkdb --repair`로 누수 chain을 회수하거나 깨진 행을 처리할지, 이번 범위에서 제외할지 정한다.

## Acceptance Criteria

- 다음 손상을 각각 만든 시험 DB에서 `checkdb`가 문제를 찾고 클래스와 행 OID(누수는 chain head OID)를 보고한다.
  - stub이 지워진 chain을 가리키는 행
  - stub이 다른 chain에 재사용된 slot을 가리키는 행(stamp 불일치)
  - stub의 길이와 chain의 전체 길이가 다른 행, 중간 chunk가 빠진 chain
  - 어떤 행도 참조하지 않는 chain
- 정상 OOS DB에서 거짓 보고가 없다. 이 DB에는 vacuum 전 DELETE 행, vacuum 전 UPDATE의 옛 chain, 여러 chunk에 걸친 값, relocation된 행이 포함된다.
- OOS가 없는 DB에서 기존 `checkdb` 결과와 출력이 바뀌지 않는다.
- ANALYSIS에서 정한 실행 방식(기본 검사 또는 별도 옵션), SA와 online 모드의 동작, 보고 형식이 manual 또는 이슈에 기록된다.
