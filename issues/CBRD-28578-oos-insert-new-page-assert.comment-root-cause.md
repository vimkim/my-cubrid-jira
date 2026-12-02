## 원인 분석 결과 (재현 확인)

DROP된 OOS 파일의 bestspace 힌트(빈 공간이 있는 페이지 후보)가 파일 삭제 뒤에도 남는다. 같은 VFID를 다시 쓰는 새 OOS 파일이 그 힌트를 따라 페이지를 읽으면서 assertion이 걸린다. 코드 위치는 develop `fc874e82ad` 기준이다.

### 발생 순서

1. `DROP TABLE` 문장 실행 시점에 `oos_remove_file`이 그 파일의 OOS bestspace 힌트를 지운다(`oos_file.cpp:1285`).
2. vacuum은 DROP 트랜잭션의 commit postpone에서야 파일 삭제를 통보받는다(`vacuum.c:6866`). 그 전까지 vacuum은 앞선 UPDATE·DELETE가 남긴 이 파일의 OOS chain을 지울 수 있다. 이때 `oos_delete_chain` → `oos_stats_update` → `oos_stats_add_bestspace`(`oos_file.cpp:3707` → `1103`)가 삭제될 파일의 힌트를 다시 넣는다.
   - heap은 vacuum 통보 뒤에 bestspace를 지운다(`vacuum.c:6881`, `heap_bestspace_drop`). OOS에는 이에 해당하는 단계가 없다.
   - OOS 파일을 만들 때(`oos_create_file_internal`, `oos_file.cpp:1234`)에도 같은 VFID의 힌트를 지우지 않는다.
3. 파일이 삭제된 뒤 새 OOS 파일이 같은 VFID를 받는다. CBRD-27151 이후 영구 파일 삭제는 페이지를 하나씩 해제하지 않으므로, 디스크의 이전 페이지 이미지는 페이지 타입과 영구 LSA를 그대로 가진다.
4. 새 파일의 첫 INSERT에서 `oos_find_best_page`가 남은 힌트의 페이지를 `OLD_PAGE_MAYBE_DEALLOCATED`로 fix한다(`oos_file.cpp:686`). 이전 이미지가 버퍼에 올라온다. 소유권 검사(`:728`)는 fix 뒤에 실행되므로 힌트만 버리고 버퍼 프레임은 남는다.
5. 이어서 `file_alloc`이 같은 페이지를 새로 할당한다. `pgbuf_fix(NEW_PAGE)`가 이전 타입과 영구 LSA를 가진 버퍼 프레임을 만나 `page_buffer.c:2633` assertion에서 종료한다.

### 재현

develop `fc874e82ad`과 같은 소스의 debug 빌드에서, SQL 세션 순서로 시점을 맞춰 재현했다. gdb는 추적에만 썼다.

- OOS 값이 있는 테이블을 MVCC UPDATE한다. 이 UPDATE가 vacuum이 지울 OOS chain을 남긴다.
- 다른 세션 C가 snapshot을 잡아 vacuum을 잠시 막는다.
- 세션 A가 `DROP TABLE`을 하고 commit을 미룬다. 그 사이 세션 C가 끝나 vacuum이 chain을 지우며 힌트를 다시 넣는다.
- A가 commit한 뒤 새 OOS 테이블을 만들어 큰 값을 INSERT한다.

| 시도 | 결과 |
| --- | --- |
| 위 순서 3회 | 3회 모두 `page_buffer.c:2633` assertion. 스택은 CI와 같다(`file_alloc:5453` ← `oos_file_alloc_new:3157` ← `oos_alloc_page_with_reclaim` ← `oos_find_best_page`) |
| 대조군: vacuum이 DROP 전에 chain을 지우게 한 경우 1회 | 정상 INSERT |
| CI 케이스 쌍 `cbrd_26659_oos_dml_forms` → `cbrd_26659_oos_fk_actions`, 중간에 서버 재시작(checkpoint 대신) | assertion |

assertion에는 조건 두 가지가 모두 필요하다. 하나는 재사용된 VFID에 남은 힌트이고, 다른 하나는 디스크에 이전 타입의 페이지 이미지가 있는 것이다. 한 번도 기록되지 않은 페이지라면 읽기가 실패할 뿐 assertion은 걸리지 않는다. 남은 힌트가 생기는 창은 DROP 문장 실행부터 commit까지라서 짧다. CI에서 간헐적으로 발생한 이유와, 새 DB로 78회 실행해도 재현되지 않은 이유가 이것으로 설명된다.

처음 의심한 후보들의 결론은 다음과 같다.

- CBRD-27151의 일괄 버퍼 정리(`pgbuf_discard_pages_of_sectors`)가 페이지를 놓치는 경우: 이번 결함을 설명하는 데 필요 없다. 페이지는 정리가 끝난 뒤 남은 힌트를 따라 다시 읽혔다.
- OOS 페이지를 해제할 때 버퍼가 정리되지 않는 경우: 사용자 페이지 해제는 항상 `pgbuf_dealloc_page`가 내용을 지운다(`file_manager.c:6700-6710`).

### 확인하지 못한 점

- CI에서 실제로 힌트를 남긴 것이 바로 앞 케이스 `cbrd_26659_oos_dml_forms`의 UPDATE와 DROP이었다는 점은 추론이다. CI DB가 남아 있지 않다.
- release 빌드에서의 결과는 코드상 무해해 보인다. 페이지 내용을 비우고 새 페이지 로그를 남긴 뒤 헤더를 덮어쓰기 때문이다. 시험하지는 않았다.

### 수정 방향

다음 두 가지를 함께 적용하는 방향으로 진행한다.

1. vacuum이 파일 삭제를 통보받은 뒤 OOS 힌트를 지운다. heap의 `heap_bestspace_drop`과 같은 위치다. 삭제될 파일에 힌트를 더할 수 있는 경로가 모두 닫힌 뒤에 지우게 된다.
2. OOS 파일을 만들 때 같은 VFID의 힌트를 지운다. 이전 파일의 힌트를 더할 수 있는 쪽은 파일 삭제 뒤 남지 않으므로, 생성 시점의 정리는 다시 깨지지 않는다.

힌트가 가리키는 페이지를 fix하기 전에 소유권을 확인하는 방어책은 페이지마다 파일 헤더를 읽어야 하는 비용이 있다. 그래서 이번 수정에서는 제외하고 후속 검토 대상으로 남긴다.
