# restoredb -d로 지정한 복원 시각이 1시간 이르게 해석될 수 있다

**한 줄 요약**: `restoredb -d`가 날짜 구조체의 서머타임 필드(`tm_isdst`)를 초기화하지 않아 지정한 시각보다 1시간 이른 시각까지 복원하거나 복원을 거부할 수 있으며, CBRD-28849의 회귀 테스트 중 기존 TC `itrack_10004`가 간헐적으로 실패해 발견했다.

## Issue Triage

**이슈 수행 목적**: `restoredb -d dd-mm-yyyy:hh:mm:ss`가 항상 사용자가 지정한 시각으로 복원하게 한다.

**이슈 수행 이유**: 같은 명령을 반복해도 시각이 지정한 대로 해석될 때와 1시간 이르게 해석될 때가 있다. develop debug 빌드에서 같은 명령을 120회 실행했을 때 66회가 1시간 일렀다. 초기화하지 않은 메모리 값에 따라 달라지므로 사용자가 예측하거나 피하기 어렵다.

**영향**: `restoredb -d`로 특정 시점까지 복원하는 운영자가 대상이다. 백업 뒤 1시간 안의 시각을 지정하면 "백업 시각보다 뒤여야 한다"는 오류로 복원이 거부된다. 1시간이 지난 시각을 지정하면 1시간 이른 시점까지만 복원되어 그 사이에 커밋된 변경이 빠질 수 있다. 뒤의 경우는 코드에 근거한 추론이며 재현하지 않았다. release 빌드에서는 120회 모두 올바르게 해석됐지만, 같은 코드라서 안전하다고 볼 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 후보는 `mktime`을 부르기 전에 `tm_isdst`를 -1로 두는 것이다. `flashback`의 날짜 해석 코드가 이미 이렇게 한다.

---

## Description

`restoredb`는 `-d`로 받은 문자열을 [`parse_up_to_date`](https://github.com/CUBRID/cubrid/blob/a20ed83b8e2cc0c656cc2a355afce88351aea34d/src/executables/util_sa.c#L960)로 `struct tm`에 채운 뒤 [`mktime`](https://github.com/CUBRID/cubrid/blob/a20ed83b8e2cc0c656cc2a355afce88351aea34d/src/executables/util_sa.c#L1125-L1126)에 넘긴다. 이 구조체는 초기화하지 않은 지역 변수이고, `parse_up_to_date`는 일·월·연·시·분·초만 채운다. 서머타임 여부를 뜻하는 `tm_isdst`에는 스택에 남아 있던 값이 그대로 들어간다. 이 값이 양수이면 `mktime`은 입력을 서머타임 시각으로 보고 1시간 이른 시각을 돌려준다.

같은 형식을 읽는 [`parse_date_string_to_time`](https://github.com/CUBRID/cubrid/blob/a20ed83b8e2cc0c656cc2a355afce88351aea34d/src/executables/util_cs.c#L5547)(`flashback`)은 구조체를 0으로 초기화하고 `tm_isdst = -1`을 넣어 이 문제가 없다.

### 관찰한 결과

백업 시각보다 앞선 시각(`15-01-2026:12:00:00`)을 지정하면 `restoredb`가 해석한 시각을 오류 메시지에 출력하고 멈춘다. 시간대마다 40회씩 실행했다.

| 빌드 | 시간대 | 12:00으로 해석 | 11:00으로 해석 |
|---|---|---|---|
| debug | Asia/Seoul | 15 | 25 |
| debug | UTC | 17 | 23 |
| debug | America/New_York | 22 | 18 |
| release | 세 시간대 합계 | 120 | 0 |

기존 shell TC `itrack_10004`도 수정이 없는 develop [`a20ed83b8e`](https://github.com/CUBRID/cubrid/commit/a20ed83b8e2cc0c656cc2a355afce88351aea34d) debug 빌드에서 5회 중 1회 같은 이유로 실패했다.

```text
+ recover_time=23-12-2026:11:55:45
The time(Wed Dec 23 10:55:45 2026) specified must be after the time(Wed Dec 23 11:55:44 2026) of the specified backup.
```

### 확인하지 못한 것

- 1시간 이른 시점까지 복원되어 커밋된 변경이 빠지는 경우는 직접 재현하지 않았다.
- 유지보수 중인 릴리스의 태그 v10.2.19, v11.0.17, v11.2.9, v11.3.6, v11.4.7에도 같은 코드가 있지만 실행해 보지 않았다.

## Test Build

- CUBRID 11.5.0.3687-602388f debug (develop `a20ed83b8e`에 CBRD-28849의 변경을 더한 빌드이며 `util_sa.c`는 develop과 같다)
- CUBRID 11.5.0.3677-1019fec release (같은 조건)
- CUBRID 11.5.0.3683-a20ed83 debug (`itrack_10004`)

## Repro

빈 디렉터리에서 debug 빌드로 실행한다.

```bash
cubrid createdb --db-volume-size=20M --log-volume-size=20M rt en_US
cubrid backupdb -S -D "$PWD" rt
for i in $(seq 40); do
  PAD=$(head -c $((i * 37)) /dev/zero | tr '\0' x) \
    cubrid restoredb -B "$PWD" -d 15-01-2026:12:00:00 rt 2>&1 | grep -o 'The time([^)]*)'
done | sort | uniq -c
```

`PAD`는 환경 변수의 크기를 바꿔 스택에 남는 값을 달라지게 한다.

## Expected Result

40회 모두 `The time(Thu Jan 15 12:00:00 2026)`이다.

## Actual Result

일부가 `The time(Thu Jan 15 11:00:00 2026)`으로 1시간 이르다.

## Acceptance Criteria

- 위 재현 절차에서 debug와 release 빌드 모두 40회 전부 지정한 시각으로 해석된다.
- `itrack_10004`가 반복 실행에서 계속 통과한다.
