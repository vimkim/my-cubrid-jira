# [OOS] OOS 값을 INSERT하다가 새 OOS 파일 페이지를 할당할 때 cub_server가 pgbuf_fix NEW_PAGE assertion으로 비정상 종료한다

**한 줄 요약**: develop CI(PR #8895, unit test만 바꾼 PR)의 SQL 회귀 테스트에서 OOS 키를 가진 테이블에 처음 INSERT할 때 cub_server가 `pgbuf_fix_debug`의 NEW_PAGE assertion으로 죽었다. 새로 할당받은 OOS 데이터 페이지가 이전에 쓰이던 내용으로 버퍼에 남아 있었던 원인을 찾고 고쳐야 한다.

## Issue Triage

**이슈 수행 목적**: OOS 값을 INSERT하다가 OOS 파일에 새 페이지를 할당할 때, 이미 버퍼에 남아 있던 이전 페이지 이미지를 받는 일이 없어야 한다. 그래서 debug 빌드에서는 assertion으로 서버가 죽지 않고, release 빌드에서는 잘못된 페이지 상태를 쓰지 않아야 한다.

**이슈 수행 이유**: 2026-12-02 develop 기반 CI run에서 `sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_fk_actions.sql`을 실행하던 cub_server가 `page_buffer.c:2633`의 `assert (fetch_mode != NEW_PAGE || pgbuf_is_lsa_temporary (pgptr))`에서 종료했다. 호출 경로는 `file_alloc` ← `oos_file_alloc_new` ← OOS INSERT다. 이 assertion은 새로 할당받은 페이지가 이전 용도의 페이지 타입과 영구 LSA를 가진 채 버퍼에 남아 있을 때만 걸린다. 따라서 페이지 할당·해제와 버퍼 정리 사이의 불변식이 깨졌을 가능성이 있다.

**영향**: 확인된 범위는 debug 빌드 CI의 서버 비정상 종료 1회와, 그로 인한 SQL 회귀 테스트 실패다. 같은 develop 커밋을 포함한 다른 두 PR에서는 같은 케이스가 통과했고, 이 케이스는 이전 CI 153회 실행에서 실패하지 않았다. 그래서 간헐적으로 발생하는 문제로 본다. debug 빌드에서는 서버가 죽어 해당 시점의 트랜잭션이 끊기고, CI 결과가 PR과 무관하게 빨갛게 나온다. release 빌드에서는 assertion이 없으므로, 남아 있던 페이지 이미지가 새 페이지로 쓰일 때 데이터나 복구에 어떤 결과가 생기는지 아직 모른다. 이것이 ANALYSIS에서 확인할 가장 중요한 질문이다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 발생 상황

- CI: CUBRID/cubrid PR #8895, GitHub Actions run 46882227666 attempt 1, job `sql / shard sql 09`, 2026-12-02T14:53:58Z
- 엔진: `59128a630c51e095cbcdfc2c92d6227592c34fde`. develop `fc874e82ad`에 unit test 파일 2개만 바꾼 커밋이다. 서버 소스(`src/`)는 develop `fc874e82ad`와 같다.
- 빌드: CI `optdebug` 빌드 (`cubridci/cubridci:develop`, `-m optdebug`)
- 테스트케이스: `sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_fk_actions.sql` (cubrid-testcases `a86a99543dc7229ca87a15f5df9ffbdf9b19cd22`)
- 같은 shard에서 바로 앞에 같은 DB로 실행된 OOS 케이스 8개(`cbrd_26659_oos_alt_duplicate`부터 `cbrd_26659_oos_dml_forms`까지)는 모두 통과했다.

서버는 이 테스트케이스의 첫 INSERT에서 종료했다. 5107바이트 `BIT VARYING` 키를 가진 두 행을 FK 부모 테이블에 넣는 문장이다. 이 값은 OOS(out-of-row storage)로 저장된다.

```sql
insert into t_fk_parent values
  (1, 101, 7, cast(concat(repeat('a1', 1701), repeat('b2', 1703), repeat('c3', 1703)) as bit varying)),
  (2, 202, 7, cast(concat(repeat('a1', 1701), repeat('b2', 1703), repeat('c3', 1702), 'c4') as bit varying));
```

### Actual Result

```
cub_server: src/storage/page_buffer.c:2633: char* pgbuf_fix_debug(THREAD_ENTRY*, const VPID*, PAGE_FETCH_MODE,
PGBUF_LATCH_MODE, PGBUF_LATCH_CONDITION, const char*, int, const char*):
Assertion `fetch_mode != NEW_PAGE || pgbuf_is_lsa_temporary (pgptr)' failed.
```

CI 테스트 프레임워크가 core에서 뽑아 `.err` 파일에 남긴 assertion 스레드의 스택이다. core 파일 자체는 CI 산출물에 남아 있지 않다.

```
#8  pgbuf_fix_debug (fetch_mode=NEW_PAGE, request_mode=PGBUF_LATCH_WRITE, caller_file=".../file_manager.c")
#9  file_alloc (f_init=oos_vpid_init_new, ...)                         file_manager.c:5453
#10 oos_file_alloc_new (page_type=PAGE_OOS)                             oos_file.cpp:3157
#11 oos_alloc_page_with_reclaim
#12 oos_find_best_page (rec_length=5144, result=OOS_FINDSPACE_NOTFOUND)
#13 oos_insert_single_page_batch
#14 oos_insert_many
#15 heap_oos_insert_serialized_values
#16 heap_oos_finalize_record
#17 locator_finalize_oos_record
#18 locator_insert_force
#19 locator_attribute_info_force
#20 qexec_execute_insert
```

- 할당하려던 페이지: VPID {8514, 0}. 새로 만든 OOS 파일 VFID {8512, 0}의 첫 데이터 페이지다. 파일 헤더는 8512, OOS 헤더 페이지는 8513이다. 이 값은 frame #9의 undo 로그 데이터에서 읽었다.
- 클라이언트(JDBC)는 연결 끊김 오류 `-21019`를 받았다. 다음 INSERT는 부모 행이 없어 `-922`(`ER_FK_INVALID`)로 실패했다.

### Expected Result

INSERT가 두 행을 넣고 끝난다. 새 OOS 데이터 페이지는 할당 시점에 버퍼에 이전 페이지 이미지가 없거나, 있더라도 할당 전에 정리되어 있어야 한다.

### assertion이 뜻하는 상태

`pgbuf_fix`는 `NEW_PAGE` 모드에서 페이지 내용을 비우고 쓴다. 그런데 페이지가 이미 버퍼에 있었고(버퍼 히트), 그 버퍼가 이전 용도의 페이지 타입과 영구 LSA를 갖고 있으면 이 assertion이 걸린다. 디스크에서 새로 읽은 페이지나 정상적으로 해제된 페이지라면 이 조건에 걸리지 않아야 한다. 즉 페이지 8514는 이전에 다른 파일의 페이지로 쓰였고, 해제되거나 그 파일이 삭제된 뒤에도 버퍼에서 정리되지 않은 채 다시 할당된 것으로 보인다.

### 재현 시도

develop `fc874e82ad`와 같은 소스의 debug 빌드(-O0)와 cubrid-testkit으로 해당 케이스를 78회 실행했지만 재현되지 않았다. 모두 같은 testcase revision이다.

- 테스트 디렉터리 전체 반복 41회 (새 DB, DB 재사용)
- CI shard 09의 실행 순서 1..323을 한 DB에서 1회
- 단일 파일 36회

CI와 다른 점은 빌드 최적화 수준(optdebug와 -O0), 테스트 러너(CTP와 testkit), 장비, 그리고 gdb 부착이다. 그래서 타이밍에 따라 발생하는 경쟁 조건일 가능성을 배제할 수 없다.

### ANALYSIS에서 확인할 질문

1. 페이지 8514가 할당 전에 어떤 파일의 어떤 페이지로 버퍼에 있었는가? VFID 8512는 이 테스트케이스가 방금 만든 테이블의 OOS 파일이다. 임시 파일 페이지는 임시 LSA를 가지므로 assertion에 걸리지 않는다. 그래서 이전 주인은 이미 삭제된 다른 영구 파일일 가능성이 크다(추론). 같은 shard의 앞선 OOS 케이스들은 테이블 생성과 DROP을 반복한다.
2. 이 버퍼가 정리되지 않은 경로는 어디인가? 후보는 다음과 같다. 원인으로 확인된 것은 아니다.
   - CBRD-27151(`063d84e537`, #7785) 이후 영구 파일 삭제는 페이지를 하나씩 해제하지 않는다. `file_manager.c:4209`에서 `pgbuf_discard_pages_of_sectors()`로 버퍼 페이지를 한꺼번에 버린 뒤 섹터를 반납한다. 이 함수는 "그 섹터의 페이지를 동시에 fix하는 쪽이 없다"는 전제를 호출자에게 요구한다. 큰 파일에 쓰는 pool 스캔 경로는 BCB mutex 없이 `bufptr->vpid`를 읽어 후보를 고른다. vacuum, flush 등이 이 전제를 깰 수 있는지 확인이 필요하다.
   - OOS 파일의 페이지 단위 해제(reclaim)와 재할당 사이에 버퍼 정리가 빠지는 경로가 있는지 확인이 필요하다.
3. release 빌드에서 같은 상황이 생기면 결과는 무엇인가? 이전 페이지 이미지의 LSA와 flush 상태가 새 페이지의 복구·flush에 영향을 주는지 확인이 필요하다.

### 관련 이슈

- CBRD-27151: 영구 파일 삭제 시 섹터 단위 일괄 버퍼 정리를 도입했다. 위 후보 경로와 관련된다.
- CBRD-28012: OOS reclaim을 commit 시점에 처리하도록 바꿨다(#8841). 이번 CI 실패를 발견한 PR #8895는 이 이슈의 unit test 후속 PR이다.
- CBRD-28378: 동시 OOS INSERT가 할당 직후의 빈 OOS 페이지를 조건부 latch로 노리다 BCB가 LRU 밖에 남는 문제다. 같은 OOS 페이지 할당·버퍼 프레임 영역이라, 이 상태가 버퍼 정리를 빗겨가게 하는지 함께 확인할 가치가 있다.
- 비슷한 assertion을 다룬 기존 이슈 CBRD-20064, CBRD-21019, CBRD-22248은 다른 조건이라 중복이 아니다.
