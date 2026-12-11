# [STORAGE] SA 모드 볼륨 추가·삭제가 이전 볼륨의 링크를 boot_Db_parm보다 먼저 디스크에 확정하지 않는다

**한 줄 요약**: PR #8544(CBRD-26249, `delvoldb`) 리뷰에서 SA 모드 + DWB 사용 시 `dwb_synchronize`가 데이터 볼륨을 fsync하지 않는다는 점(F4)을 확인했고, 같은 순서 문제가 `addvoldb -S`에도 있음을 추가로 관찰하여, SA 모드 볼륨 추가·삭제의 디스크 반영 순서를 보장하도록 다루는 후속 이슈다.

## Issue Triage

**이슈 수행 목적**: SA 모드에서 영구 볼륨을 추가하거나 삭제하다가 OS 크래시나 전원 차단이 나도, 재기동이 볼륨 정보 불일치로 거부되지 않게 한다.

**이슈 수행 이유**: 재기동은 볼륨 0의 `boot_Db_parm`이 세는 볼륨 수와, 이전 볼륨 헤더에 기록된 다음 볼륨 링크(또는 `_vinf` 파일)가 서로 맞아야 모든 볼륨을 마운트한다. 그런데 SA 모드의 `addvoldb -S`와 PR #8544의 `delvoldb -S`는 이전 볼륨의 링크를 `boot_Db_parm`보다 먼저 fsync하지 않는다. DWB(double write buffer)를 켠 기본 설정에서는 코드가 "디스크에 반영해야 한다"며 호출하는 `dwb_synchronize`조차 데이터 볼륨을 fsync하지 않는다. strace로 실제 I/O 순서를 확인했다.

**영향**: SA 유틸리티로 볼륨을 추가·삭제하는 운영자와 DBA가 대상이다. 문제가 되려면 유틸리티 실행 중 수 밀리초에서 수 초의 구간에 OS 크래시나 전원 차단이 나야 한다. 프로세스 크래시(FI 포함)는 이미 발행된 write가 페이지 캐시에 남으므로 안전하다. 그 구간에 사고가 나면 재기동이 `ER_BO_INCONSISTENT_NPERM_VOLUMES` 또는 볼륨 마운트 실패로 멈출 수 있다. 로그는 WAL로 먼저 확정되므로 커밋된 데이터 손실은 예상하지 않지만, 수동 복구나 `restoredb`가 필요할 수 있다. 이 결과는 소스 분석에 근거하며 전원 차단 재현은 하지 않았다. 발생 빈도는 미상이다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

영구 볼륨을 추가하면 이전 볼륨 헤더에 새 볼륨으로 가는 링크를 쓰고, 볼륨 0의 `boot_Db_parm`에 늘어난 볼륨 수를 저장한다. 삭제는 그 반대로 링크를 끊고 볼륨 수를 줄인다. 재기동은 `boot_Db_parm`을 읽은 뒤 `_vinf` 파일로 볼륨 목록을 얻고, `_vinf`가 없거나 깨졌거나 볼륨 수가 맞지 않으면 볼륨 헤더 링크를 따라가며 볼륨을 찾는다([`boot_find_rest_permanent_volumes`](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/transaction/boot_sr.c#L1065-L1131)). 찾은 수가 `boot_Db_parm`보다 적으면 `ER_BO_INCONSISTENT_NPERM_VOLUMES`로 재기동을 거부한다.

이 판단은 DWB 복구([boot_sr.c:2464](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/transaction/boot_sr.c#L2464))와 로그 recovery보다 먼저 일어난다. 따라서 DWB 파일이나 로그에 올바른 페이지가 남아 있어도, 볼륨 파일에 실제로 기록된 링크와 `boot_Db_parm`이 어긋나고 `_vinf`로도 볼륨 목록을 맞추지 못하면 재기동 단계에서 바로잡을 기회가 없다. 링크가 `boot_Db_parm`보다 먼저 디스크에 확정되어야 하는 이유다. `addvoldb`는 `_vinf` 파일에 새 볼륨 줄을 fsync 없이 덧붙이므로(`O_APPEND` 후 `write`), 같은 사고에서 `_vinf`가 이전 볼륨 수로 남으면 `boot_Db_parm`과 수가 맞지 않아 링크 탐색 경로로 떨어질 수 있다. 이 상호작용이 실제로 어떤 결과를 내는지는 ANALYSIS에서 확인할 사항이다.

### 원인 1: SA 모드에서 `dwb_synchronize`가 데이터 볼륨을 fsync하지 않는다

`dwb_synchronize`는 DWB를 비운 뒤, 모든 볼륨이 동기화되지 않았다고 판단할 때만 대상 볼륨을 직접 `fsync`한다([double_write_buffer.cpp:2879](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/storage/double_write_buffer.cpp#L2879)). SA 모드에서는 이 판단이 틀린다.

- [`dwb_write_block`](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/storage/double_write_buffer.cpp#L2107-L2108)은 볼륨별로 쓴 페이지 수를 `SERVER_MODE`에서만 센다.
- 그래서 SA 모드의 [`dwb_flush_block`](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/storage/double_write_buffer.cpp#L2364-L2404)은 모든 볼륨을 "Flushed by helper"로 보고 fsync를 건너뛴다.
- [`dwb_flush_force`](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/storage/double_write_buffer.cpp#L3756)는 그래도 `all_sync = true`를 돌려주므로, `dwb_synchronize`는 마지막 `fsync (vol_fd)`도 하지 않는다.
- 볼륨 파일은 `O_RDWR`로만 열리며 `O_SYNC`/`O_DSYNC`가 없다.

결과적으로 SA 모드 + DWB on에서는 DWB 파일만 fdatasync되고 데이터 볼륨은 유틸리티 종료 시점에야 fsync된다. `dwb_synchronize`를 호출하는 다른 SA 경로(`disk_format`, `boot_dbparm_save_volume`, `logpb_checkpoint`, 백업·복사 경로 등)도 같은 동작을 공유한다. 이 중 어느 경로가 실제로 순서 보장에 의존하는지는 ANALYSIS에서 확인할 사항이다.

### 원인 2: `addvoldb -S`는 이전 볼륨의 링크를 fsync하지 않는다

[`disk_format`](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/storage/disk_manager.c#L724-L726)은 `disk_set_link (..., DISK_FLUSH)`로 이전 볼륨 헤더를 쓴 뒤, 새 볼륨만 동기화한다([disk_manager.c:801-802](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/storage/disk_manager.c#L801-L802)). 이어서 [`boot_dbparm_save_volume`](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/transaction/boot_sr.c#L6353-L6389)이 볼륨 0의 `boot_Db_parm`을 쓰고 볼륨 0을 동기화한다. 이전 볼륨을 fsync하는 단계가 없으므로 DWB 설정과 무관하게 순서가 보장되지 않는다. DWB off에서는 볼륨 0(`boot_Db_parm`)이 먼저 fsync되고 이전 볼륨은 종료 단계에서야 동기화되는 순서가 관찰되었다.

### 관찰한 I/O 순서

PR #8544 head [`244559bbd7`](https://github.com/CUBRID/cubrid/commit/244559bbd7bd356be3f59ec6816c0f6625d6d34a) debug 빌드에서 `strace -f -y -e trace=openat,write,fsync,fdatasync,unlink`로 추적하고 write 데이터의 페이지 헤더(VPID)를 디코드했다. 볼륨 3개(`dvs`, `dvs_x001`, `dvs_x002`) 기준이다. `addvoldb`가 지나는 경로(`disk_format`, `disk_set_link`, `boot_dbparm_save_volume`, DWB)는 PR이 바꾸지 않았으며 develop [`dd84074ab8`](https://github.com/CUBRID/cubrid/commit/dd84074ab80659cbc9300d01b36803c032a7a06c)와 같은 코드다. `1|0`은 `dvs_x001`의 볼륨 헤더(링크), `0|129`는 `boot_Db_parm` 페이지다.

| 작업 | DWB | 관찰한 순서 |
|---|---|---|
| `addvoldb -S` (x002 추가) | on | write `1\|0`(새 링크) → `_vinf` write → DWB fdatasync → write `0\|129` → … → 종료 시 fsync `dvs`, `dvs_x001`, `dvs_x002` |
| `addvoldb -S` (x002 추가) | off | write `1\|0` → fsync `dvs_x002` → write `0\|129` → **fsync `dvs`** → … → 종료 단계에서야 fdatasync `dvs_x001` |
| `delvoldb -S -i 2` (PR #8544) | on | write `1\|0`(링크 끊음) → write `0\|129` → unlink `dvs_x002` → 종료 시에야 fsync `dvs_x001` |
| `delvoldb -S -i 2` (PR #8544) | off | write `1\|0` → **fsync `dvs_x001`** → write `0\|129` → unlink |
| `delvoldb` rollback undo (FI 100003 후 재기동) | on | write `1\|0`(링크 복원) → DWB fdatasync → write `0\|129` → 끝에서야 fsync `dvs_x001` |
| `delvoldb` rollback undo (FI 100003 후 재기동) | off | write `1\|0` → **fsync `dvs_x001`** → write `0\|129` |

PR #8544의 `delvoldb`는 링크를 바꾼 뒤 `dwb_synchronize`를 명시적으로 호출한다([`disk_unlink_volume`](https://github.com/CUBRID/cubrid/blob/244559bbd7bd356be3f59ec6816c0f6625d6d34a/src/storage/disk_manager.c#L2727-L2746), [`disk_rv_undo_unlink_volume`](https://github.com/CUBRID/cubrid/blob/244559bbd7bd356be3f59ec6816c0f6625d6d34a/src/storage/disk_manager.c#L3087-L3108)). 그래서 DWB off에서는 순서가 지켜지지만, DWB on에서는 원인 1 때문에 지켜지지 않는다. PR 리뷰에서는 이 문제를 비차단(P3)으로 분류했다. 원인이 develop 코드에 있고 `addvoldb -S`도 해당되어 별도 이슈로 분리한다.

### 재현 방법 (I/O 순서)

임시 디렉터리에서 다음을 실행한다. DWB off는 `cubrid.conf`에 `double_write_buffer_size=0`을 추가한다.

```bash
export CUBRID_DATABASES=$PWD/databases CUBRID_TMP=$PWD/tmp CUBRID_CONF_FILE=$PWD/cubrid.conf
mkdir -p databases tmp && : > databases/databases.txt
cp $CUBRID/conf/cubrid.conf cubrid.conf && echo 'stored_procedure=no' >> cubrid.conf
cubrid createdb --db-volume-size=20M --log-volume-size=20M dvs en_US
cubrid addvoldb -S --db-volume-size=20M -p data dvs
strace -f -y -e trace=openat,write,fsync,fdatasync -o add.trace \
  cubrid addvoldb -S --db-volume-size=20M -p data dvs
printf 'y\n' | strace -f -y -e trace=write,fsync,fdatasync,unlink -o del.trace \
  cubrid delvoldb -S -i 2 dvs    # PR #8544 이후 빌드에서만
```

`write(<dvs_x001>)` 중 첫 16바이트가 VPID `1|0`인 페이지 쓰기와 `write(<dvs>)` 중 VPID `0|129`인 페이지 쓰기 사이에 `fsync`/`fdatasync(<dvs_x001>)`가 있는지 확인한다. 페이지 헤더는 `LOG_LSA`(8바이트), `pageid`(4바이트), `volid`(2바이트) 순이다.

### 확인하지 못한 것

- 전원 차단·OS 크래시를 실제로 일으켜 재기동이 거부되는지는 재현하지 않았다. 재기동 실패는 위 순서와 `boot_find_rest_permanent_volumes` 코드에 근거한 추론이다.
- `_vinf`가 최신이면 링크 탐색을 하지 않으므로, 실제 실패 조건은 `_vinf`·링크·`boot_Db_parm` 세 가지가 어떤 조합으로 남느냐에 달려 있다.
- SERVER_MODE(CS 모드 `addvoldb`)는 볼륨별 페이지 수를 세므로 원인 1이 해당되지 않을 것으로 보이나 추적하지 않았다.
- develop 이전 릴리스(11.4 이하)는 확인하지 않았다.

### 관련 이슈

- CBRD-26249(`delvoldb` 유틸리티, PR #8544): `delvoldb`의 링크 변경과 rollback undo가 `dwb_synchronize`에 순서를 맡긴다. 이 이슈의 원인 1이 해결되면 함께 해소된다.
- CBRD-27625, CBRD-27626: 임시 용도 볼륨의 DWB 우회와 동기화 생략을 다룬다. 같은 볼륨 동기화 지점(`dwb_synchronize`, 볼륨 단위 동기화)을 바꾸므로 수정 범위가 겹칠 수 있다. 중복은 아니다.
- CBRD-23852(Closed): 유틸리티에서 DWB 사용에 따른 성능 저하를 다뤘다. 순서 보장 문제는 다루지 않았다.

## Expected Result

SA 모드에서 볼륨을 추가·삭제하거나 삭제를 rollback할 때, 이전 볼륨의 링크 변경이 `boot_Db_parm` 변경보다 먼저 디스크에 확정된다. 그 결과 어느 시점에 OS 크래시나 전원 차단이 나도, 재기동 시 링크·`_vinf`·`boot_Db_parm`이 재기동을 거부할 만큼 어긋나지 않는다.

## Actual Result

DWB on(기본값)에서는 `addvoldb -S`, `delvoldb -S`, `delvoldb` rollback undo 모두 이전 볼륨이 유틸리티 종료 전까지 fsync되지 않는다. DWB off에서도 `addvoldb -S`는 이전 볼륨 링크보다 `boot_Db_parm`을 먼저 fsync한다.

## Acceptance Criteria

- 위 strace 확인에서 SA 모드 `addvoldb -S`, `delvoldb -S`, `delvoldb` rollback undo 모두, DWB on/off 양쪽에서 이전 볼륨 링크가 `boot_Db_parm`보다 먼저 fsync된다.
- `dwb_synchronize`가 SA 모드에서 대상 볼륨을 실제로 동기화하는지, 아니면 호출자가 이를 기대하지 않도록 계약과 주석이 정리되었는지 ANALYSIS에서 결정하고 그 결과가 반영된다.
- 기존 볼륨 추가·삭제 TC(예: `cbrd_26249`)가 계속 통과한다.
