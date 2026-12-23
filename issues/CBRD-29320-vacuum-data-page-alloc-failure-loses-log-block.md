# [Vacuum] 디스크가 가득 차 vacuum data에 페이지를 추가하지 못하면, 버퍼에서 꺼낸 log block이 사라져 vacuum되지 않는다

**한 줄 요약**: 디스크가 가득 찬 동안 vacuum data에 새 페이지를 할당하지 못하면, 이미 버퍼에서 꺼낸 log block의 정보가 사라져 그 block에서 지운 행이 영구히 vacuum되지 않는다. [PR #9447](https://github.com/CUBRID/cubrid/pull/9447)을 리뷰하다가 발견했지만, 그 PR의 변경과 상관없이 이전부터 있던 결함이다.

## Issue Triage

**이슈 수행 목적**: vacuum data에 페이지를 추가하지 못해도 log block 정보를 잃지 않고, 디스크 공간이 돌아오면 그 block을 vacuum한다.

**이슈 수행 이유**: `vacuum_consume_buffer_log_blocks ()`는 block을 버퍼에서 꺼낸 뒤에 저장할 페이지를 할당한다. 할당에 실패하면 꺼낸 block을 되돌리지 않고 반환한다. develop `5d86d4e3a3` release 빌드에서 디스크를 실제로 가득 채워 재현했다.

**영향**: 디스크가 가득 찼던 서버는 공간을 확보한 뒤에도 문제가 남는다. 재현에서는 지운 300,000행 중 256,279행이 heap에 남았다. 서버를 재시작해도 정리되지 않았고, `checkdb`는 `Found not vacuumed entries in heap.`(-1179)로 실패했다. 조회 결과는 맞았다. 이 문제는 디스크가 가득 찬 동안 vacuum할 log block이 쌓여 vacuum data에 새 페이지가 필요해질 때 생긴다. 현장에서 얼마나 자주 생기는지는 모른다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

[AI 작성] 이 본문은 AI가 엔진 코드와 로컬 실행 결과를 보고 작성했다. 실행해서 확인한 것과 코드로만 확인한 것을 나누어 적었다.

로그를 쓰는 스레드는 MVCC 작업이 있는 log block의 정보를 메모리 버퍼에 넣는다. vacuum master는 그 정보를 꺼내 디스크에 있는 vacuum data에 추가하고, vacuum은 vacuum data에 있는 block만 처리한다. 그래서 버퍼에서 꺼낸 뒤 vacuum data에 넣지 못한 block은 처리 대상에서 빠진다.

### 발생 과정

코드를 읽고 정리한 순서다. 소스 위치는 모두 develop `5d86d4e3a3` 기준이다.

1. `vacuum_consume_buffer_log_blocks ()`가 버퍼에서 block 하나를 꺼낸다([vacuum.c:5864](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/query/vacuum.c#L5864)).
2. vacuum data의 마지막 페이지가 가득 차 있으면 `file_alloc ()`으로 새 페이지를 할당한다([vacuum.c:5902](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/query/vacuum.c#L5898-L5914)). 볼륨에 빈 공간이 없고 디스크가 가득 차 볼륨을 늘릴 수도 없으면 실패한다.
3. release 빌드는 오류를 반환한다. 꺼낸 block의 정보는 지역 변수에만 있으므로 여기서 사라진다.
4. `vacuum_data::update ()`는 이 반환값을 확인하지 않는다([vacuum.c:9552](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/query/vacuum.c#L9552)). vacuum master는 다음 주기에 다음 block을 꺼내고, 공간이 없으면 같은 방식으로 또 잃는다.
5. 공간이 돌아와 할당에 성공하면 새 페이지는 비어 있다. 이때 그 사이에 빠진 block은 vacuum이 필요 없는 block으로 취급되어, 항목 없이 건너뛴다([vacuum.c:5936](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/query/vacuum.c#L5936-L5942)). `last_blockid`가 그 뒤로 넘어가므로 재시작 때도 다시 찾지 않는다.

### 실행해서 확인한 것

아래 Repro의 스크립트를 세 가지 조건에서 한 번씩 실행했다. 모두 release 빌드다.

| 빌드 | 데이터 디스크 | 페이지 할당 실패 | 버퍼가 가득 차 버린 block | 재시작 뒤 heap에 남은 행 | `checkdb` |
|---|---|---|---|---|---|
| develop `5d86d4e3a3` | 가득 참 | 1,326회 | 6,193개 | 300,000개 중 256,279개 | 실패(-1179) |
| develop `5d86d4e3a3` | 여유 있음 | 0회 | 0개 | 0개 | 정상 |
| PR #9447 적용 빌드 | 가득 참 | 5,404회 | 0개 | 300,000개 중 152,627개 | 실패(-1179) |

- 디스크에 여유가 있으면 같은 작업에서 문제가 생기지 않는다.
- 첫 번째 결과에는 [CBRD-28863](https://jira.cubrid.org/browse/CBRD-28863)의 결함도 섞여 있다. 할당이 계속 실패하면 버퍼가 제때 비워지지 않아 가득 차고, 그 뒤의 block은 버퍼에 들어가지 못한다.
- PR #9447은 CBRD-28863을 고쳐 버퍼가 가득 차도 block을 버리지 않는다. 그래도 세 번째 결과처럼 행이 남는다. 따라서 이 결함은 CBRD-28863을 고쳐도 해결되지 않는다.

### 코드로만 확인한 것

- **debug 빌드**: 할당에 실패하면 `assert_release (false)`가 서버를 중단시킨다. 실행하지 않았다.
- **다른 버전**: release/10.2, 11.0, 11.2, 11.3, 11.4의 소스도 block을 꺼낸 뒤 페이지를 할당하고, 실패하면 그대로 반환하며, 호출자가 반환값을 무시한다. 실행하지 않았으므로 `Affects Version/s`에는 develop(guava)만 적었다.
- **인덱스**: 재현에 쓴 테이블에는 인덱스가 없다. 인덱스의 지운 키도 같은 block 정보로 정리하므로 남을 것으로 보이지만 확인하지 않았다.

### ANALYSIS에서 확인할 것

- 기본 설정에서는 vacuum이 얼마나 밀려야 생기는가. 재현에서는 DB 페이지를 4 KB, vacuum log block을 로그 페이지 4개로 줄였다.
- 이미 이 상태가 된 DB에서 남은 행을 정리할 방법이 있는가.

### 관련 이슈

- [CBRD-28863](https://jira.cubrid.org/browse/CBRD-28863): 버퍼가 가득 차서 block을 **넣지 못할 때** 잃는다. 이 이슈는 버퍼에서 **꺼낸 뒤에** 잃는 문제다.
- [CBRD-29069](https://jira.cubrid.org/browse/CBRD-29069): stand-alone 부트가 실패해 버퍼의 block이 vacuum data에 들어가지 않는다. 디스크 공간과는 관계가 없다.

## Test Build

- CUBRID 11.5.0.3696-5d86d4e, 64bit release, Linux x86_64
- 비교용: CUBRID 11.5.0.3695-03705d2, 64bit release. PR #9447의 첫 커밋이며, block을 넘겨주는 코드는 PR의 `1e57d7c5f9`와 같다.

## Repro

작은 tmpfs를 데이터 디스크로 써서 가득 채운다. 오류를 주입하거나 디버거를 쓰지 않는다. 로그와 임시 볼륨은 다른 디스크에 둔다. 약 80초 걸린다.

```bash
#!/bin/bash
# 사용법: unshare -Urm bash repro.sh [full|room]    (CUBRID 환경 변수와 PATH가 설정된 셸에서, 빈 디렉터리에서 실행)
# full: 데이터 디스크를 가득 채운다. room: 같은 작업을 공간이 충분한 디스크에서 하는 대조군이다.
mode=${1:-full}; db=vacfull; size=200m; [ "$mode" = room ] && size=400m
export CUBRID_DATABASES=$PWD CUBRID_VACUUM_LOG_BLOCK_PAGES=4 CUBRID_TEMP_VOLUME_PATH=$PWD; touch databases.txt
mkdir -p data log; mount -t tmpfs -o size=$size tmpfs data || exit 1
four="db_class a, db_class b, db_class c, db_class d"
q() { csql -C -u dba "$@" $db@localhost </dev/null; }

cubrid createdb --db-volume-size=160M --log-volume-size=200M --db-page-size=4K --log-page-size=4K \
  -F $PWD/data --log-path=$PWD/log $db en_US.utf8 </dev/null >create.log 2>&1
cubrid server start $db </dev/null >start.log 2>&1
q -c "create table t (id int, v varchar(200)); insert into t select rownum, md5(rownum)||md5(rownum+1)||md5(rownum+2) from $four limit 300000;" >setup.log 2>&1
q -c "create table u (id int, v varchar(200)); insert into u select rownum, md5(rownum)||md5(rownum+1) from $four limit 200000;" >>setup.log 2>&1
q -c "update u set id = id + 1; create table filler (v varchar(200));" >>setup.log 2>&1
grep ERROR setup.log && exit 1
sleep 3

if [ "$mode" = full ]; then
  dd if=/dev/zero of=data/other_file bs=1M 2>/dev/null          # 다른 파일이 디스크를 채운 상황
  for n in 50000 5000 500 20; do                                 # 볼륨 안의 남은 공간도 쓴다
    for i in $(seq 40); do
      q -c "insert into filler select repeat('x', 200) from $four limit $n" 2>&1 | grep -q ERROR && break
    done
  done
fi

{ echo ";autocommit off"
  for i in 1 2 3 4 5 6; do echo "update u set id = id + 1;"; done  # 끝나지 않은 트랜잭션이 vacuum할 block을 쌓는다
  echo "delete from t where id <= 250000;"
  sleep 35
  rm -f data/other_file                                          # 디스크 공간을 되돌린다
  echo "delete from t where id > 250000;"
  echo "commit;"; } | csql -C -u dba $db@localhost >tran.log 2>&1
sleep 10
cubrid server stop $db </dev/null >stop.log 2>&1; cubrid server start $db </dev/null >>start.log 2>&1; sleep 8
q -c "select count(*) from t"; q -l -c "show heap capacity of t" | grep Num_recs
cubrid service stop </dev/null >>stop.log 2>&1
cubrid checkdb -S $db; echo "checkdb exit $?"
```

끝나지 않은 트랜잭션이 `u`를 여섯 번 갱신해 vacuum할 block을 쌓고, 디스크가 가득 찬 상태에서 `t`의 250,000행을 지운다. 그 뒤 공간을 되돌리고 나머지 50,000행을 지운 다음 commit한다. 남는 행 수는 실행할 때마다 다르다.

## Expected Result

공간이 돌아온 뒤 `t`의 지운 행이 모두 정리된다.

```text
        Num_recs                                : 0
checkdb exit 0
```

## Actual Result

```text
        Num_recs                                : 256279
Some inconsistencies were detected in your database.
checkdb exit 1
```

`checkdb` 오류 로그에는 `ERROR CODE = -1179`와 `Found not vacuumed entries in heap.`이 남는다. 디스크가 가득 찬 동안 서버 오류 로그에는 다음 메시지가 되풀이된다.

```text
VACUUM ERROR (thr=4341, trid=-3): Could not allocate new page for vacuum data!!!!
```
