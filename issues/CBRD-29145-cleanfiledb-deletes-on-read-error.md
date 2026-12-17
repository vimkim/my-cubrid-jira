# [cleanfiledb] class 레코드를 읽다가 일시적 오류가 나도 그 class 의 파일을 무효로 보고 cleanfiledb -c 가 삭제할 수 있다

**한 줄 요약**: PR [#9305](https://github.com/CUBRID/cubrid/pull/9305) (CBRD-29094) 리뷰에서 찾은 기존 결함이다. `cleanfiledb -c` 는 class 레코드를 읽지 못한 이유를 구분하지 않는다. 그래서 I/O 오류나 메모리 부족 같은 일시적 실패에서도 살아 있는 class 의 heap 과 B-tree 파일을 삭제 대상으로 고를 수 있다.

## Issue Triage

**이슈 수행 목적**: `cleanfiledb -c` 가 실제로 class 가 없는 파일만 삭제하게 한다. class 레코드를 읽다가 오류가 나면 아무 파일도 지우지 않고 오류로 끝나게 한다.

**이슈 수행 이유**:

- `file_is_valid_heap_file` 은 `heap_get_class_record` 의 결과가 `S_SUCCESS` 가 아니면 무조건 "무효한 class" 로 판단한다(`file_manager.c:11694-11715`).
- 이 판단에는 class 가 실제로 없는 경우(`S_DOESNT_EXIST`) 외에 `S_ERROR` 도 포함된다. `S_ERROR` 는 I/O 오류, 페이지 fix 실패, 메모리 부족에서 반환된다.
- `-c` 의 수집 단계(`file_tracker_item_collect_invalid_file`, `file_manager.c:12021`)는 그 class 의 OID 를 무효 목록에 넣는다. 그 뒤 같은 class 를 가리키는 heap, heap overflow, B-tree, B-tree overflow 파일을 모두 삭제 대상에 넣는다.
- 순회가 끝나면 `xfile_tracker_clean_invalid_file` 이 `file_delete_invalid_file` 로 그 파일들을 삭제한다(`file_manager.c:12193`).

**영향**: 운영자가 쓰레기 파일을 정리하려고 `cleanfiledb -c` 를 실행했는데, 그 순간 일시적 오류가 나면 살아 있는 테이블의 데이터 파일과 인덱스 파일이 삭제될 수 있다. 복구하려면 백업에서 복원해야 한다. 이는 소스를 읽고 추론한 결과이고, 리뷰어 두 명이 각각 같은 결론을 냈다. 실제로 재현하지는 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

PR #9305 (C++ 예외 전수조사 Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 첫 PR) 의 3차 self-review 에서 기존 결함(PRE-1)으로 보고되었다. 예외 처리와는 별개의 판단 오류라서 Epic 의 Sub-task 가 아닌 독립 이슈로 다룬다. 라인은 develop `3d41155f12` 에 PR #9305 를 적용한 상태 기준이다.

### 현재 동작

| 단계 | 위치 | 동작 |
|---|---|---|
| 1 | `file_is_valid_heap_file` (`file_manager.c:11694-11715`) | `heap_get_class_record (..., PEEK)` 가 `S_SUCCESS` 가 아니면 `false` 를 반환한다. 오류 종류는 보지 않는다. |
| 2 | `file_tracker_item_collect_invalid_file` (`file_manager.c:12021-12052`) | `false` 이면 class OID 를 무효 목록에 넣고, 그 파일을 삭제 대상(`invalid_files`)에 넣는다. |
| 3 | `xfile_tracker_clean_invalid_file` (`file_manager.c:12184-12197`) | 순회가 오류 없이 끝나면 삭제 대상 파일을 모두 삭제한다. |

### 영향받는 릴리스 (소스 확인, 미실행)

- 이 판단과 삭제 경로는 [CBRD-26527](https://jira.cubrid.org/browse/CBRD-26527)(`cleanfiledb` 숨은 유틸리티)에서 들어왔다. 그 이슈의 Fix Version 은 10.2 Patch 18, 11.0 Patch 16, 11.3 Patch 5, 11.4 Patch 5, guava 이다.
- `release/10.2`, `release/11.0`, `release/11.3`, `release/11.4` 의 `file_manager.c` 에 같은 판단(`heap_get_class_record (..., PEEK) != S_SUCCESS` 이면 무효)과 `file_delete_invalid_file` 호출이 있다. `release/11.2` 에는 이 코드가 없다.
- Affects Version 은 develop(guava)만 적었다. 다른 릴리스는 실행으로 확인하지 않았다.

### 확인할 점

- `heap_get_class_record` 가 `S_ERROR` 를 반환하면서 `er_errid ()` 를 남기는 경로가 무엇인지 정리한다. 이때 순회를 계속하면 안 되는 오류가 무엇인지도 정한다.
- 재현 방법(제안, 미실행): debug 빌드에서 class 레코드를 읽는 경로에 오류를 주입한다. 예를 들어 `heap_get_class_record` 가 특정 class OID 에서 `S_ERROR` 를 반환하게 한다. 그 상태에서 `cubrid cleanfiledb -c` 를 실행하고, 그 class 의 heap 과 인덱스 파일이 삭제되는지 확인한다.
- PR #9305 는 이 경로에서 할당 실패를 에러로 바꾸지만, `file_is_valid_heap_file` 의 판단 방식은 바꾸지 않는다.

### 관련 이슈

- [CBRD-26527](https://jira.cubrid.org/browse/CBRD-26527): 이 판단과 삭제 경로를 들여온 이슈.
- [CBRD-29094](https://jira.cubrid.org/browse/CBRD-29094): 같은 tracker 순회의 할당 실패 처리(PR #9305).
- [CBRD-29116](https://jira.cubrid.org/browse/CBRD-29116): 같은 순회에서 `heap_get_class_record` 가 할당하는 경로(1b 항목).

### Acceptance Criteria

- class 레코드를 읽다가 `S_ERROR` 가 나면 `cleanfiledb -c` 는 파일을 삭제하지 않고 오류로 끝난다.
- class 가 실제로 없는 파일은 지금처럼 삭제된다.
- 오류 주입 재현 테스트가 있다.
- CUBRID GitHub Actions CI 가 통과한다.
