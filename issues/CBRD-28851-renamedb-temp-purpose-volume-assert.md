# [STORAGE] debug 빌드에서 temp 용도 영구 볼륨이 있는 DB를 renamedb하면 log_can_skip_undo_logging의 assert로 중단된다

**한 줄 요약**: PR #8961(CBRD-27626) 리뷰에서 확인한 기존 결함으로, debug 빌드의 `cubrid renamedb`가 temp 용도 영구 볼륨(`addvoldb -p temp`)의 헤더 변경을 로깅하다가 `log_can_skip_undo_logging ()`의 `assert (false)`로 중단되고 DB가 옛 이름과 새 이름 어느 쪽으로도 구동되지 않는 상태로 남는 문제를 다루는 이슈다.

## Issue Triage

**이슈 수행 목적**: temp 용도 영구 볼륨이 있는 DB도 debug 빌드에서 `cubrid renamedb`가 끝까지 성공하고, 이름을 바꾼 DB가 `checkdb`를 통과하게 한다.

**이슈 수행 이유**: `renamedb`는 볼륨마다 `disk_set_creation ()`을 로깅 모드로 불러 볼륨 헤더의 경로를 바꾸고 `RVDK_CHANGE_CREATION` 로그를 남긴다. temp 용도 영구 볼륨의 헤더 페이지는 temporary LSA를 유지하는데, `log_can_skip_undo_logging ()`은 temporary LSA 페이지에 대한 로깅을 "로깅하면 안 되는 경우"로 보고 `assert (false)`를 둔다. develop debug 빌드에서 재현했고, 같은 시나리오의 release 빌드는 성공한다.

**영향**: debug 빌드로 개발·시험하는 개발자와 QA가 대상이다. `renamedb`가 중간에 프로세스 중단(exit 254)으로 끝나고, 볼륨 0과 로그 파일은 새 이름으로, temp 용도 볼륨과 DWB 파일은 옛 이름으로 남으며 `databases.txt`는 갱신되지 않는다. 그 결과 옛 이름으로는 볼륨 정보 파일을 찾지 못해 구동에 실패하고, 새 이름은 `databases.txt`에 없어 쓸 수 없다. release 빌드에서는 assert가 꺼져 있어 성공하므로 운영 사용자에게는 영향이 확인되지 않았다. 기존 TC(`itrack_10005`)는 `-p data` 볼륨만 쓰므로 CI가 이 경우를 검사하지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

temp 용도 영구 볼륨은 `cubrid addvoldb -p temp`로 추가하는 영구 볼륨으로, 임시 데이터만 담는다. 이 볼륨은 디스크 관리 변경을 로깅하지 않도록 만들 때 헤더와 시스템 페이지의 LSA를 temporary LSA로 바꾼다([`disk_format`, disk_manager.c:743-774](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/storage/disk_manager.c#L743-L774)). 예외로 다음 볼륨 링크(`RVDK_LINK_PERM_VOLEXT`)는 미디어 복구를 위해 이 헤더에도 로깅하며, 로그 관리자는 이 예외를 [`LOG_ISUNSAFE_TO_SKIP_RCVINDEX`](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/transaction/log_manager.c#L155-L162)와 [`LOG_IS_VOLUME_LINK_ON_TEMP_LSA_PAGE`](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/transaction/log_manager.c#L179-L184)로 알고 있다.

`renamedb`가 지나는 경로는 이 예외에 들어 있지 않다.

1. [`logpb_rename_all_volumes_files ()`](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/transaction/log_page_buffer.c#L11646-L11647)는 모든 영구 볼륨에 대해 `disk_set_creation (..., logchange = true, ...)`를 부른다. `disk_set_creation ()`을 로깅 모드로 부르는 곳은 이곳뿐이다(복사·복원 경로는 `false`).
2. [`disk_set_creation ()`](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/storage/disk_manager.c#L944)은 볼륨 헤더 페이지에 대해 `log_append_undoredo_data (RVDK_CHANGE_CREATION, ...)`를 부른다.
3. [`log_can_skip_undo_logging ()`](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/transaction/log_manager.c#L4697-L4706)은 페이지가 temporary LSA이면 `/* why do we log temporary files */` 주석과 함께 `assert (false)` 후 `true`를 돌려준다.

temp 용도 볼륨의 헤더는 temporary LSA이므로 debug 빌드는 3에서 중단된다. release 빌드는 `true`를 받아 undo 로깅을 건너뛰고 이름 변경을 마친다. 이 assert는 2016년 파일 관리자 재설계(CBRD-20185)에서 들어왔고, 같은 호출 경로의 이전 결함 [CBRD-20623](https://jira.cubrid.org/browse/CBRD-20623)은 `addr`를 설정하지 않은 문제를 고친 것이다. 그때의 TC는 `-p data` 볼륨을 쓰므로 temp 용도 볼륨에서는 이 assert가 계속 남아 있었던 것으로 보인다. 이전 릴리스에서 실제로 재현되는지는 확인하지 않았다.

### Test Build

- debug: develop [`fc874e82ad`](https://github.com/CUBRID/cubrid/commit/fc874e82ad) 위에 OOS 파일만 바꾼 개인 빌드(`11.5.0.3198-632bb59`). 바뀐 파일은 `oos_file.cpp`, `oos_file.hpp`와 단위 시험뿐이며 이 경로와 무관하다.
- debug: PR #8961 head [`7eeb0302f4`](https://github.com/CUBRID/cubrid/commit/7eeb0302f42b0d2f43a1415b9f7482581939133e) (`11.5.0.3321`). PR은 이 경로를 바꾸지 않는다.
- release: develop [`dd84074ab8`](https://github.com/CUBRID/cubrid/commit/dd84074ab80659cbc9300d01b36803c032a7a06c) (`11.5.0.3368-dd84074`).

### Repro

빈 임시 디렉터리에서 실행한다. 서버는 띄우지 않는다(모두 SA 모드).

```bash
mkdir -p e1 && cd e1 && : > databases.txt
export CUBRID_DATABASES=$PWD
cubrid createdb --db-volume-size=20M --log-volume-size=20M e1db en_US.utf8
cubrid addvoldb -S -p temp --db-volume-size=20M e1db
cubrid renamedb e1db e1db2; echo renamedb_rc=$?
ls; cat databases.txt
cubrid spacedb -S e1db
```

### Expected Result

`renamedb`가 0으로 끝나고, 모든 볼륨(`e1db2`, `e1db2_x001`)과 로그가 새 이름으로 바뀌며, `databases.txt`에 `e1db2`가 등록되고 `cubrid checkdb -S e1db2`가 통과한다. release 빌드(`dd84074ab8`)는 이렇게 동작했다.

### Actual Result

debug 빌드(`632bb59`, `7eeb0302f4` 모두 같은 결과):

```text
cubrid: ../src/transaction/log_manager.c:4621: bool log_can_skip_undo_logging(THREAD_ENTRY*, LOG_RCVINDEX, const LOG_TDES*, LOG_DATA_ADDR*): Assertion `false' failed.
renamedb_rc=254
```

중단 뒤 파일과 등록 상태는 다음과 같다.

- 새 이름: `e1db2`, `e1db2_keys`, `e1db2_lgat`, `e1db2_lginf`, `e1db2_vinf`
- 옛 이름으로 남음: `e1db_x001`(temp 용도 볼륨), `e1db_dwb`
- `databases.txt`: `e1db`만 등록되어 있다.
- `cubrid spacedb -S e1db`: `Unable to locate volume information path file ".../e1db_vinf"` 후 실패(rc 1)
- `cubrid checkdb -S e1db2`: `Database "e1db2" is unknown` (rc 1)

대조 시험으로 `-p temp` 대신 `-p data`를 쓴 같은 절차는 debug 빌드에서도 `renamedb` rc 0, `checkdb -S` rc 0이다.

### ANALYSIS에서 확인할 사항

- `renamedb`가 temp 용도 볼륨 헤더의 `RVDK_CHANGE_CREATION`을 로깅해야 하는지, 로깅하지 않아도 이름 변경의 원자성과 재시작 복구가 유지되는지. release 빌드가 undo를 건너뛸 때 redo 로그와 페이지 LSA가 어떻게 처리되는지도 같이 확인한다.
- `renamedb`가 중간에 실패했을 때(이 assert가 아니더라도) 볼륨·로그 파일 이름과 `databases.txt`가 어긋난 채 남는 것이 기존에 허용된 동작인지.
- 10.2부터 11.4까지 이전 릴리스의 debug 빌드에서도 같은지.

### 관련 이슈

- [CBRD-20623](https://jira.cubrid.org/browse/CBRD-20623): 같은 호출 경로(`renamedb` → `disk_set_creation` → `log_can_skip_undo_logging`)의 2016년 결함. 원인은 `addr` 미설정이었고 `-p data` TC로 수정이 확인되었다. 이 이슈는 temp 용도 볼륨이라는 다른 조건이다.
- [CBRD-27571](https://jira.cubrid.org/browse/CBRD-27571): temp 용도 볼륨 헤더가 temporary LSA를 유지한다는 같은 전제를 보상 로그 경로가 몰라서 assert가 난 결함. 그 수정은 `RVDK_LINK_PERM_VOLEXT`만 다룬다.
- [CBRD-27626](https://jira.cubrid.org/browse/CBRD-27626): 이 결함을 발견한 리뷰의 대상 이슈([PR #8961](https://github.com/CUBRID/cubrid/pull/8961), [리뷰 보고서](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-27626/pr-8961-review.md)).
