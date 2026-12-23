# [STORAGE] 볼륨 추가·삭제와 되돌리기가 링크와 boot_Db_parm을 재기동에 필요한 순서로 디스크에 확정하지 않는다

**한 줄 요약**: PR #8544(CBRD-26249, `delvoldb`) 리뷰에서 시작한 후속 이슈로, 영구 볼륨을 추가·삭제하거나 되돌리는 중에 전원이 나가도 재기동이 거부되지 않도록 볼륨 링크와 `boot_Db_parm`의 디스크 반영 순서를 보장한다.

## Issue Triage

**이슈 수행 목적**: 영구 볼륨을 추가·삭제하거나 이를 되돌리는 중에 OS 크래시나 전원 차단이 나도, 재기동이 볼륨 정보 불일치로 거부되지 않게 한다.

**이슈 수행 이유**: 볼륨을 추가하는 코드에는 이전 볼륨의 링크를 fsync하는 단계가 없다. DWB(double write buffer)를 끄면 SA 모드와 서버 모드 모두 `boot_Db_parm`이 링크보다 먼저 쓰인다. 추가를 되돌릴 때는 DWB 설정과 상관없이 링크가 확정되기 전에 볼륨 파일이 지워진다. DWB를 켠 SA 모드에서는 CBRD-28873의 문제 때문에 볼륨 추가와 `delvoldb`도 순서를 어긴다. I/O 추적으로 확인했다.

**영향**: `addvoldb`나 `delvoldb`를 쓰는 운영자와 DBA가 대상이다. 유틸리티 실행 중이나 재기동 복구 중의 짧은 구간에 OS 크래시나 전원 차단이 나야 한다. 프로세스만 죽으면 이미 쓴 내용이 페이지 캐시에 남아 안전하다. 그 구간에 사고가 나면 재기동이 거부되어 수동 복구나 `restoredb`가 필요할 수 있다. 재기동 거부는 fsync되지 않은 파일을 이전 내용으로 되돌린 상태에서 확인했다. 실제 전원 차단은 시험하지 않았고 발생 빈도는 미상이다.

**이슈 수행 방안**: 볼륨 추가와 그 되돌리기에서 아래 Acceptance Criteria의 순서대로 볼륨을 fsync한다. SA 모드의 DWB가 볼륨을 fsync하지 않는 원인은 CBRD-28873(PR #9287)에서 고친다. 그 수정으로 볼륨 추가가 느려지므로, 새 볼륨을 초기화할 때는 DWB를 거치지 않게 한다. 서버 모드의 볼륨 추가 방식도 함께 바뀐다.

---

## Description

영구 볼륨을 추가하면 이전 볼륨 헤더에 새 볼륨으로 가는 링크를 쓰고, 볼륨 0의 `boot_Db_parm`에 늘어난 볼륨 수를 저장한다. 삭제는 그 반대다. 재기동은 `_vinf` 파일로 볼륨 목록을 얻고, 수가 맞지 않으면 볼륨 헤더의 링크를 따라가며 찾는다([`boot_find_rest_permanent_volumes`](https://github.com/CUBRID/cubrid/blob/ef1c2b9b929a1b4e5d061a81673d555c2d30ff8a/src/transaction/boot_sr.c#L1067-L1141)). 찾은 수가 `boot_Db_parm`보다 적으면 `ER_BO_INCONSISTENT_NPERM_VOLUMES`로 재기동을 거부하고, 많으면 받아들인다.

이 판단은 DWB 복구와 로그 복구보다 먼저 일어난다. 따라서 DWB 파일이나 로그에 올바른 페이지가 있어도 바로잡을 기회가 없다. 추가할 때는 링크가, 삭제할 때는 `boot_Db_parm`이 먼저 디스크에 확정되어야 한다.

### 원인 1: SA 모드의 DWB는 데이터 볼륨을 fsync하지 않는다 (CBRD-28873에서 수정)

[`dwb_write_block`](https://github.com/CUBRID/cubrid/blob/ef1c2b9b929a1b4e5d061a81673d555c2d30ff8a/src/storage/double_write_buffer.cpp#L2109-L2111)이 볼륨별로 쓴 페이지 수를 `SERVER_MODE`에서만 세기 때문에, SA 모드에서는 `dwb_synchronize`가 fsync 없이 성공을 돌려준다. 볼륨 추가·삭제의 순서뿐 아니라 커밋된 데이터의 유실로도 이어지며, 자세한 내용과 수정은 CBRD-28873에 있다. 이 이슈는 그 수정을 전제로 한다.

### 원인 2: 볼륨을 추가할 때 이전 볼륨의 링크를 fsync하지 않는다

[`disk_format`](https://github.com/CUBRID/cubrid/blob/ef1c2b9b929a1b4e5d061a81673d555c2d30ff8a/src/storage/disk_manager.c#L762-L769)은 이전 볼륨 헤더에 링크를 쓰지만, 끝에서는 [새 볼륨만 동기화한다](https://github.com/CUBRID/cubrid/blob/ef1c2b9b929a1b4e5d061a81673d555c2d30ff8a/src/storage/disk_manager.c#L843-L846). 이어서 `boot_dbparm_save_volume`이 `boot_Db_parm`을 쓴다. 서버 모드 + DWB on에서는 DWB가 볼륨을 모두 fsync해서 드러나지 않는다. DWB off에서는 서버 모드의 `addvoldb -C`도 해당된다.

### 원인 3: 볼륨 추가를 되돌릴 때도 순서가 보장되지 않는다

undo 함수 [`pgbuf_rv_flush_page`](https://github.com/CUBRID/cubrid/blob/ef1c2b9b929a1b4e5d061a81673d555c2d30ff8a/src/storage/page_buffer.c#L16241-L16268)는 되돌린 `boot_Db_parm`과 링크를 쓰기만 하고 fsync하지 않는다. 그 뒤 새 볼륨 파일이 지워지므로, 링크가 존재하지 않는 파일을 가리키는 상태가 디스크에 남을 수 있다.

### 관찰한 I/O 순서

CBRD-28873의 수정이 없는 develop [`ef1c2b9b92`](https://github.com/CUBRID/cubrid/commit/ef1c2b9b929a1b4e5d061a81673d555c2d30ff8a) debug 빌드에서 `strace`로 추적했다. `delvoldb`는 PR #8544 head [`ea95832f84`](https://github.com/CUBRID/cubrid/commit/ea95832f840ef81573a00ca9f82bd755ee7173e2) 빌드를 썼다. 볼륨은 `dvs`, `dvs_x001`, `dvs_x002`이고 마지막 볼륨을 추가하거나 삭제했다.

| 작업 | DWB on | DWB off |
|---|---|---|
| `addvoldb -S` | 위반: 종료 때까지 볼륨 fsync 없음 | 위반: `boot_Db_parm`을 쓴 뒤 `dvs`만 fsync |
| `addvoldb -C`(서버) | 정상 | 위반: `dvs_x001` fsync 없이 `boot_Db_parm` 쓰기 |
| `addvoldb` 되돌리기(재기동 undo) | 위반: fsync 없이 `dvs_x002` 삭제 | 위반: `dvs_x002`만 fsync하고 삭제 |
| `delvoldb -S`(PR #8544) | 위반: fsync 없이 `dvs_x002` 삭제 | 정상 |

### 합성한 상태에서 확인한 결과

유틸리티를 문제 구간에서 강제 종료하고, 추적에서 한 번도 fsync되지 않은 파일만 이전 내용으로 되돌려 전원 차단 뒤의 디스크 상태를 만들었다.

| 상황 | 결과 |
|---|---|
| 볼륨 추가. 링크와 `_vinf`가 모두 이전 내용 | 재기동 거부: `Inconsistent 2 permanent volumes were found when 3 were expected` |
| 볼륨 추가. 링크나 `_vinf` 중 하나라도 최신 | 재기동 성공, 추가가 취소됨 |
| 볼륨 추가 되돌리기. 링크가 이전 내용 | 재기동 거부: `Unable to mount disk volume "dvs_x002"` |
| 볼륨 삭제(DWB on). 링크가 이전 내용 | 재기동 거부: 같은 마운트 오류 |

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

- 실제 전원 차단이나 OS 크래시는 시험하지 않았다.
- 유지보수 중인 릴리스에서는 같은 코드가 있음만 확인했고 재현하지 않았다. 백포트 여부는 따로 정해야 한다.

### 관련 이슈

- CBRD-28873(PR #9287): 원인 1을 고친다. 이 이슈의 수정은 그 위에 쌓는다.
- CBRD-26249(`delvoldb`, PR #8544): DWB on에서의 순서 위반은 원인 1이 해결되면 함께 해소된다.
- CBRD-27625, CBRD-27626(PR #8961): 임시 용도 볼륨의 DWB 우회와 동기화를 다룬다. PR #8961은 `disk_format`과 볼륨 링크의 동기화를 함께 고치므로 수정 범위가 닿아 있다. 중복은 아니다.
- CBRD-23852(Closed): 유틸리티에서 DWB 사용에 따른 성능 저하를 다뤘다. 순서 보장 문제는 다루지 않았다.

## Expected Result

영구 볼륨을 추가·삭제하거나 이를 되돌리는 중 어느 시점에 전원이 나가도, 재기동이 볼륨 정보 불일치로 거부되지 않는다.

## Actual Result

DWB off에서는 SA 모드와 서버 모드의 `addvoldb`가 모두 `boot_Db_parm`을 링크보다 먼저 확정한다. 볼륨 추가의 되돌리기는 DWB on/off 모두 링크가 확정되기 전에 볼륨 파일을 지운다. SA 모드 + DWB on에서는 원인 1 때문에 `addvoldb -S`와 `delvoldb -S`도 순서를 지키지 않는다.

## Acceptance Criteria

- 링크로 찾을 수 있는 볼륨 수가 `boot_Db_parm`의 볼륨 수보다 적은 상태가 디스크에 남지 않고, 링크가 가리키는 볼륨 파일은 항상 존재한다. DWB on/off 모두 다음 순서를 지킨다.
  - 볼륨 추가, 삭제 되돌리기: 링크 fsync → `boot_Db_parm` 쓰기
  - 볼륨 삭제, 추가 되돌리기: `boot_Db_parm` fsync → 링크 fsync → 볼륨 파일 삭제
- `delvoldb`의 순서는 PR #8544의 [`boot_dbparm_delete_last_volume`](https://github.com/CUBRID/cubrid/blob/ea95832f840ef81573a00ca9f82bd755ee7173e2/src/transaction/boot_sr.c#L6474)과 같다. `delvoldb`가 develop에 없는 동안에는 그 PR에서 확인한다.
- 기존 볼륨 추가·복사·복원 TC가 계속 통과한다.
