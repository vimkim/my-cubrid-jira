# [CDC] cubrid_log_find_lsa()가 시작 위치를 조정하고도 CUBRID_LOG_SUCCESS_WITH_ADJUSTED_LSA 대신 CUBRID_LOG_SUCCESS를 반환하는 문제

**한 줄 요약**: CDC 클라이언트가 요청한 시각의 로그가 없어 서버가 추출 시작 위치를 다른 시각으로 조정해도, `cubrid_log_find_lsa()`는 정상일 때와 같은 `CUBRID_LOG_SUCCESS`(0)를 반환한다. 조정 사실을 호출자가 반환값으로 알 수 있게 하는 이슈다.

## Issue Triage

**이슈 수행 목적**: CDC 클라이언트가 `cubrid_log_find_lsa()`의 반환값으로 "요청한 시각에서 시작"과 "다른 시각으로 조정되어 시작"을 구분할 수 있게 한다.

**이슈 수행 이유**: 공개 헤더 `cubrid_log.h`에는 `CUBRID_LOG_SUCCESS_WITH_ADJUSTED_LSA`(2)가 정의되어 있고 이를 반환하는 코드도 있지만, 앞선 조건문이 같은 경우를 먼저 처리해 실행되지 않는다. develop 계열 debug 빌드에서 재현했다. 같은 코드가 `release/11.2`, `release/11.3`, `release/11.4`에도 있다(소스 확인, 실행하지 않음).

**영향**: 요청한 시각의 로그가 이미 없으면 클라이언트는 그보다 뒤의 로그부터 받으면서도 성공으로 인식한다. 그 사이의 변경이 빠졌을 가능성을 반환값으로 감지할 수 없다. 조정 사실은 서버 에러 로그에 NOTIFICATION(-1292)으로만 남는다. 실제 고객 사례는 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

`cubrid_log_find_lsa (time_t *timestamp, uint64_t *lsa)`는 주어진 시각에 해당하는 로그 위치(LSA)를 찾아, CDC 추출을 시작할 위치를 돌려준다. 요청한 시각에 맞는 로그가 없으면 서버는 가장 오래된 로그나 최신 로그로 위치를 조정하고 `ER_CDC_ADJUSTED_LSA`(-1292)로 응답한다.

클라이언트 라이브러리는 이 응답을 정상 응답과 똑같이 처리한다. 줄 번호는 develop `b702ce40750680577559efad6e868093082dc72c`의 `src/api/cubrid_log.c` 기준이다.

```c
/* cubrid_log_find_start_lsa () */
if (reply_code == NO_ERROR || reply_code == ER_CDC_ADJUSTED_LSA)   /* 1454 */
  {
    ...
    return CUBRID_LOG_SUCCESS;
  }
else if (reply_code == ER_CDC_ADJUSTED_LSA)                        /* 1466: 도달하지 않음 */
  {
    ...
    return CUBRID_LOG_SUCCESS_WITH_ADJUSTED_LSA;                   /* 1476 */
  }
```

호출자인 `cubrid_log_find_lsa()`도 `CUBRID_LOG_SUCCESS`가 아닌 값을 모두 `CUBRID_LOG_LSA_NOT_FOUND`(-7)로 바꾼다(1540-1543행). 따라서 1454행의 조건만 고치면, 지금은 성공하는 호출이 실패로 바뀐다.

`timestamp`에는 실제 시작 시각이 담긴다. 그러나 정상 응답에서도 요청 시각 이후 첫 COMMIT/ABORT/HA 상태 레코드의 시각으로 바뀔 수 있으므로(`log_manager.c`의 `cdc_get_lsa_with_start_point()`), 값이 달라졌다는 것만으로는 조정 여부를 판정할 수 없다.

이 코드는 CDC 인터페이스를 처음 병합한 커밋 `d0ed5d0006`(CBRD-23842, 2021-09-07)부터 있었다.

### ANALYSIS에서 확인할 사항

- **의도 여부**: 조정된 경우에도 0을 반환하도록 일부러 바꾼 것인지 확인되지 않았다. CBRD-23842의 이슈 본문에서는 이 반환값에 대한 설명을 찾지 못했다.
- **호환성**: 반환값이 2로 바뀌면 `!= CUBRID_LOG_SUCCESS`를 실패로 처리하는 기존 클라이언트가 조정된 경우에 중단될 수 있다. 기존 테스트케이스도 두 방식이 섞여 있다. `api06`, `api11`, `api12`, `api13`, `cbrd_27081`은 0만 성공으로 보고, `cbrd_27022`, `cbrd_27779`, `cbrd_28072`는 2도 성공으로 본다.
- **대안**: 0을 유지하기로 하면, 쓰이지 않는 반환 코드와 분기를 정리하고 조정 여부를 확인하는 방법을 문서화할지 결정해야 한다.

## Test Build

- 재현한 빌드: CUBRID 11.5.0 (11.5.0.3549-3d41155) 64bit debug, Linux
- 소스만 확인한 브랜치: `release/11.2`, `release/11.3`, `release/11.4`

## Repro

1. `cubrid.conf`에 `supplemental_log=1`, `error_log_level=NOTIFICATION`을 설정하고 DB를 만들어 서버를 시작한다.

```bash
cubrid createdb --db-volume-size=20M --log-volume-size=20M adjlsa en_US
cubrid server start adjlsa
csql -u dba adjlsa -c "create table t (a int); insert into t values (1);"
```

2. 아래 프로그램을 빌드한다.

```c
/* find_lsa.c */
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include "cubrid_log.h"

int
main (int argc, char **argv)
{
  time_t in = (time_t) atoll (argv[3]), t = in;
  uint64_t lsa = 0;
  int rc;

  cubrid_log_set_extraction_timeout (10);
  rc = cubrid_log_connect_server ("localhost", atoi (argv[1]), argv[2], "dba", "");
  if (rc != CUBRID_LOG_SUCCESS)
    {
      printf ("connect rc=%d\n", rc);
      return 1;
    }
  rc = cubrid_log_find_lsa (&t, &lsa);
  printf ("rc=%d in=%lld out=%lld\n", rc, (long long) in, (long long) t);
  cubrid_log_finalize ();
  return 0;
}
```

```bash
gcc -o find_lsa find_lsa.c -I$CUBRID/include -L$CUBRID/lib -lcubridcs
```

3. DB 생성 전 시각(하루 전)과 미래 시각(한 시간 뒤)으로 각각 실행한다. `<port>`는 `cubrid_port_id` 값이다.

```bash
./find_lsa <port> adjlsa $(( $(date +%s) - 86400 ))
./find_lsa <port> adjlsa $(( $(date +%s) + 3600 ))
```

## Expected Result

시작 위치가 조정된 두 호출은 `CUBRID_LOG_SUCCESS_WITH_ADJUSTED_LSA`(2)를 반환한다. 이 기대값은 헤더의 정의와 도달하지 않는 분기를 근거로 하며, ANALYSIS에서 확정한다.

## Actual Result

두 호출 모두 정상 호출과 같은 0을 반환한다.

| 요청 시각 | 반환값 | 실제 시작 시각과 요청 시각의 차이 | 서버 에러 로그 |
|---|---|---|---|
| 로그가 있는 시각 | 0 | 0초 | 없음 |
| 하루 전 (DB 생성 전) | 0 | +86390초 | -1292 |
| 한 시간 뒤 | 0 | -3599초 | -1292 |

```text
NOTIFICATION *** file ../src/transaction/log_manager.c, line 17404  CODE = -1292, Tran = -1, EID = 7
Cannot find the log lsa at the time (Mon Dec 21 13:45:36 2026). Log lsa is adjusted to the time (Tue Dec 22 13:45:26 2026).
```

보관 로그가 삭제되어 요청 시각의 로그가 없는 상황은 직접 재현하지 않았다. 소스에서는 이 경우도 같은 `ER_CDC_ADJUSTED_LSA`로 응답한다(`cdc_find_lsa()`).
