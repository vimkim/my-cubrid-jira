# [XASL] LOB 열이 있는 하위 테이블이 50개 안팎일 때 DELETE FROM ALL을 실행하면 서버가 비정상 종료한다

**한 줄 요약**: 상위 테이블에 `DELETE FROM ALL`을 실행할 때 클라이언트가 이미 해제된 메모리에 LOB 열 정보를 써서 잘못된 실행 계획을 보내고, 이를 읽은 서버가 SIGSEGV로 종료되는 결함을 다룬다. PR [#9236](https://github.com/CUBRID/cubrid/pull/9236)을 리뷰하다가 찾은 기존 결함이며, 그 PR 때문에 생긴 문제는 아니다.

## Issue Triage

**이슈 수행 목적**: 하위 테이블과 LOB 열의 개수와 관계없이 `DELETE FROM ALL`이 정상 실행되고 서버가 종료되지 않게 한다.

**이슈 수행 이유**: 하위 테이블의 LOB 열 목록을 실행 계획(XASL 스트림)에 저장하는 중에 스트림 버퍼가 `realloc`으로 옮겨져도, 저장 함수는 옮기기 전 주소에 계속 쓴다. 특별한 설정 없이 `DELETE` 문 하나로 재현된다.

**영향**: 서버 프로세스가 종료되어, 같은 데이터베이스를 쓰는 다른 세션의 트랜잭션도 중단된다. develop(debug, release)과 11.4.7(debug)에서 재현했다. 하위 테이블마다 LOB 열이 10개이면 하위 테이블이 50~56개(11.4.7은 52~59개)일 때 모두 종료됐다. 이 구간을 벗어나면 정상 실행되므로, 테이블을 추가하다가 특정 개수에서 갑자기 나타난다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

상위 테이블 `p`를 상속(`UNDER`)한 하위 테이블들이 자기 LOB 열을 가지고 있으면, `DELETE FROM ALL p`는 하위 테이블마다 LOB 열 번호 목록을 실행 계획에 넣는다. 서버는 이 목록으로 삭제할 행의 LOB 파일을 찾는다.

이 목록을 저장하는 도중에 스트림 버퍼의 크기가 모자라면 버퍼를 늘리면서 주소가 바뀔 수 있다. 그러면 그 뒤에 저장하는 목록의 위치는 새 버퍼에 기록되지 않는다. 서버는 기록되지 않은 자리의 값을 위치로 읽고, 잘못된 주소에 접근해 종료된다.

이 이슈에서 LOB은 값을 외부 파일에 저장하는 타입이다. develop에서는 CBRD-26929(`c1d6e687bf`)부터 `BFILE`, `CFILE`이고, 그 이전 빌드와 11.4에서는 `BLOB`, `CLOB`이다.

하위 테이블마다 행을 하나씩 넣고, 하위 테이블을 하나씩 늘리면서 `DELETE FROM ALL`을 실행한 결과는 다음과 같다(SA 모드).

| 하위 테이블마다 LOB 열 | 시험한 하위 테이블 수 | develop debug, release | 11.4.7 debug |
|---|---|---|---|
| 10개 | 44~64개 | 50~56개에서 모두 비정상 종료 | 52~59개에서 모두 비정상 종료 |
| 2개 | 52~62개 | 56개에서 비정상 종료 | 58개, 59개에서 비정상 종료 |

위 범위에서 나머지 개수는 모두 정상이었다. 하위 테이블이 10개여도 LOB 열이 600개씩이면 세 빌드가 모두 실패했다.

## Test Build

- CUBRID 11.5.0 develop (`11.5.0.3539-5c72a93`), debug build, Linux x86_64
- CUBRID 11.5.0 develop (`11.5.0.3515-5ec2446`), release build, Linux x86_64
- CUBRID 11.4.7 (`11.4.7.2010-1e7b71d`), debug build, Linux x86_64

## Repro

다음을 `repro.sh`로 저장하고 빈 디렉터리에서 실행한다. develop은 `bash repro.sh BFILE 54`, 11.4는 `bash repro.sh BLOB 54`로 실행한다.

```bash
#!/bin/bash
# usage: bash repro.sh <BFILE|BLOB> <number of child tables>
TYPE=$1; N=$2
mkdir -p lob
cubrid createdb --db-volume-size=64M --log-volume-size=64M -B "$PWD/lob" xasldb en_US.utf8
{
  echo "CREATE TABLE p (id INT);"
  for i in $(seq 1 $N); do
    echo "CREATE TABLE c$i UNDER p (b0 $TYPE, b1 $TYPE, b2 $TYPE, b3 $TYPE, b4 $TYPE, b5 $TYPE, b6 $TYPE, b7 $TYPE, b8 $TYPE, b9 $TYPE);"
    echo "INSERT INTO c$i (id, b0) VALUES ($i, BIT_TO_$TYPE (X'4141'));"
  done
} > schema.sql
csql -S -u dba -i schema.sql xasldb
cubrid server start xasldb
csql -C -u dba -c "DELETE FROM ALL p;" xasldb
```

하위 테이블을 비워 두면 실행 계획의 크기가 달라져, 46~64개 범위에서는 재현되지 않았다.

## Expected Result

54개 행이 삭제되고 서버가 계속 실행된다. 하위 테이블을 40개로 줄이면 세 빌드 모두 이렇게 동작한다.

```text
40 rows affected.
```

## Actual Result

세 빌드 모두 서버 프로세스가 종료되고 csql은 다음 오류를 출력한다.

```text
ERROR: Your transaction has been aborted by the system due to server failure or mode change.
Exiting ...
```

SA 모드에서는 csql이 SIGSEGV로 종료된다. 다음은 develop debug 빌드에서 하위 테이블 10개, LOB 열 600개로 실행한 콜스택이다. 11.4.7도 같은 함수에서 종료된다.

```text
#0  or_unpack_int (ptr=0x555558f5e0e0 <Cannot access memory>)       object_representation.c:1201
#1  stx_restore_int_array (nelements=600)                           stream_to_xasl.c:1456
#2  stx_build_update_class_info                                     stream_to_xasl.c:4336
#3  stx_restore_update_class_info_array (num_classes=1)             stream_to_xasl.c:4383
#4  stx_build_delete_proc                                           stream_to_xasl.c:4699
#5  stx_build_xasl_node                                             stream_to_xasl.c:2890
#6  stx_restore_xasl_node                                           stream_to_xasl.c:1014
#7  stx_map_stream_to_xasl                                          stream_to_xasl.c
#8  xcache_get_clone                                                xasl_cache.c:1382
```

release 빌드는 같은 구성의 SA 모드에서 종료되지 않고 `ERROR: Internal Error. 159 requested attributes were not found.` 오류를 냈다. 기록되지 않은 자리에 남아 있던 값에 따라 증상이 달라진다.

## Additional Information

### 원인 분석

소스 위치는 develop `3d41155f12` 기준이다.

1. [`xts_save_upddel_class_info ()`](https://github.com/CUBRID/cubrid/blob/3d41155f12ea968a2e2ff547ff21ad1d1be7dd56/src/query/xasl_to_stream.c#L4080-L4099)는 위치 목록을 쓸 자리를 예약하고, 그 주소를 포인터 `p`에 담는다.
2. 이어서 하위 테이블마다 `xts_save_int_array ()`를 호출한다. 이 함수가 부르는 [`xts_reserve_location_in_stream ()`](https://github.com/CUBRID/cubrid/blob/3d41155f12ea968a2e2ff547ff21ad1d1be7dd56/src/query/xasl_to_stream.c#L9308-L9331)은 공간이 모자라면 `realloc`으로 스트림 버퍼를 늘린다.
3. 버퍼가 다른 주소로 옮겨져도 `p`는 갱신되지 않는다. 그 뒤의 `or_pack_int (p, offset)`은 해제된 메모리에 쓰고, 새 버퍼의 해당 자리에는 위치가 기록되지 않는다.
4. 서버의 [`stream_to_xasl.c`](https://github.com/CUBRID/cubrid/blob/3d41155f12ea968a2e2ff547ff21ad1d1be7dd56/src/query/stream_to_xasl.c#L4354-L4370)는 그 자리의 값을 검사 없이 위치로 사용해 스트림 밖의 주소를 읽는다.

```c
p = &xts_Stream_buffer[offset];
for (i = 0; i < upd_cls->num_subclasses; i++)
  {
    offset = xts_save_int_array (upd_cls->lobfile_attr_ids[i], upd_cls->num_lobfile_attrs[i]);  /* may realloc */
    ...
    p = or_pack_int (p, offset);   /* p still points into the old buffer */
  }
```

develop debug 빌드의 csql을 valgrind로 실행하면 해제된 메모리에 쓰는 위치가 나온다.

```text
Invalid write of size 4
   at or_pack_int (object_representation.c:1180)
   by xts_save_upddel_class_info (xasl_to_stream.c:4083)
   by xts_save_upddel_class_info_array (xasl_to_stream.c:4131)
   by xts_process_delete_proc (xasl_to_stream.c:4546)
 Address is 7,248 bytes inside a block of size 16,384 free'd
   at realloc
   by xts_reserve_location_in_stream (xasl_to_stream.c:9314)
   by xts_save_int_array (xasl_to_stream.c:2660)
   by xts_save_upddel_class_info (xasl_to_stream.c:4078)
```

버퍼는 처음에 16,384바이트이고, 모자랄 때마다 늘어난다. 이 경계가 위 반복문 안에 걸릴 때만 문제가 생기므로 하위 테이블 수의 특정 구간에서만 재현된다. `realloc`이 같은 주소에서 버퍼를 늘리면 문제가 드러나지 않는다.

### 버전 범위

- 10.2, 11.0, 11.2, 11.3의 `xts_save_upddel_class_info ()`에도 같은 코드가 있다. 실행해서 확인하지는 않았다.
- PR #9236(`61758f91f4`)의 release 빌드에서도 하위 테이블 50~56개에서 똑같이 종료된다.

### ANALYSIS에서 확인할 사항

- 저장할 때마다 버퍼의 시작 주소로부터 쓸 위치를 다시 계산하는 방향이 후보다. 고쳐서 시험하지는 않았다.
- UPDATE는 이 목록을 만들지 않으므로 이 경로를 지나지 않는다.

### 관련 이슈

- [CBRD-28387](https://jira.cubrid.org/browse/CBRD-28387): 같은 파일에서 XASL 스트림의 초기화되지 않은 바이트를 0으로 채우는 이슈다(PR #9236). 원인이 다르며 이 결함은 남는다.
- [CBRD-28096](https://jira.cubrid.org/browse/CBRD-28096): XASL 스트림에 저장 프로시저 시그니처를 복사할 때 원본 버퍼를 4바이트 넘어 읽는 결함이다. 같은 파일의 다른 함수다.
- [CBRD-28888](https://jira.cubrid.org/browse/CBRD-28888): `DELETE`가 하위 테이블의 LOB 값을 읽을 때의 결함이다. 실행 단계의 문제로 원인이 다르다.
