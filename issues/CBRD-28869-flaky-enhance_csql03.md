# [TC][flaky] _enhance_csql03.sh: csql ;k 트랜잭션 종료 검사(4번)가 간헐적으로 NOK가 된다

`shell/_01_utility/_38_csql/_enhance_csql03/cases/_enhance_csql03.sh`

**한 줄 요약**: develop CI에서 csql 세션 명령 `;k`(트랜잭션 목록 조회와 종료) TC인 _enhance_csql03이 4번 검사에서만 드물게 NOK가 된다. 백그라운드로 띄운 csql 연결과 `;k 2` 종료 처리를 기다리지 않고 출력 줄 수를 세는 TC 타이밍 문제인지, `;k` 동작 결함인지 가릴 이슈다.

## Issue Triage

**이슈 수행 목적**: _enhance_csql03이 같은 엔진과 같은 TC에서 일관되게 통과하게 하고, 4번 검사의 실패가 TC 타이밍 때문인지 csql `;k` 결함 때문인지 판정한다.

**이슈 수행 이유**: 최근 14일(2026-11-30 ~ 2026-12-13) 동안 develop 대상 PR 4개에서 4회 실패했다(통과 1,660회, 실패율 0.2%). 같은 엔진·TC 커밋에서 실패와 통과가 함께 나온 묶음이 1건이다. 4회 모두 같은 4번 검사만 NOK였고, 각 실행에서 같은 shard에서 실패한 TC는 이 TC 하나뿐이었다. 보관된 2026-10-14 이후 기록에서는 실패 5회 / 통과 약 2,800회다.

**영향**: 무관한 PR의 CI가 이 TC 하나로 실패해 재실행이나 조사가 필요하다. 실패한 실행의 csql 출력이 남지 않아, 지금은 `;k 2`가 트랜잭션을 종료하지 못한 경우(제품 결함)를 배제할 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 4번 검사가 하는 일

```bash
#4. Test run ;k when login with sysadm
sh a.sh &
csql -udba $db --sysadm >output4.log 2>&1 <<csqlcmd3
;k
;k 2
;k
csqlcmd3

if [ `grep '2(.*)' output4.log|wc -l` -le 2 ] && [ `grep '1(.*)' output4.log|wc -l` -le 2 ]
then
 write_ok
else
 write_nok
fi
```

`a.sh`는 다른 csql 세션을 열고 `;shell_c sleep 6000`으로 연결을 유지한다.

```bash
csql -udba csql03>outputa.log 2>&1 <<csqlcmd0
;ch
;sy
;shell_c sleep 6000
;shell
csqlcmd0
```

- `sh a.sh &` 직후 연결을 기다리지 않고 바로 sysadm csql을 실행한다. 첫 `;k` 시점에 백그라운드 세션이 이미 연결됐는지, 트랜잭션 인덱스 2가 그 세션인지는 보장되지 않는다.
- `;k 2`로 종료한 트랜잭션이 바로 다음 `;k` 목록에서 사라지는지도 보장되지 않는다. 종료가 비동기로 처리되면 인덱스 2가 한 번 더 출력될 수 있다.

### 증상

4회 모두 4번 검사에서 `grep '2(.*)' output4.log | wc -l`이 3이 되어 NOK였다. 나머지 1~3번, 5~7번 검사는 모두 OK였다. 서버 오류 로그에 `Internal Error`는 없었다.

```text
_enhance_csql03-3 : OK
_enhance_csql03-4 : NOK
_enhance_csql03-5 : OK
...
+ sh a.sh
++ grep '2(.*)' output4.log
++ wc -l
+ '[' 3 -le 2 ']'
+ write_nok
```

CI에는 `output4.log` 내용이 남지 않아, 세 번째 줄이 어느 `;k` 출력에서 나왔는지는 확인하지 못했다.

| run | 날짜 | PR | shard | TC 소요 시간 |
|---|---|---|---|---|
| 48702706542 | 2026-12-11 | #9071 | 43 | 31.0s |
| 48435251227 | 2026-12-10 | #9108 | 39 | 30.7s |
| 47966329215 | 2026-12-08 | #8886 | 20 | 30.6s |
| 47530317006 | 2026-12-05 | #8672 | 04 | 31.1s |

- 통과한 실행의 소요 시간 중앙값은 31.7초(범위 30~52초)다. 실패한 실행도 같은 범위라 서버 비정상 종료나 러너 정지로 보이지 않는다.
- 네 PR은 모두 develop 대상이고 변경 내용이 서로 다르다(복제 레코드, 히스토그램, BLOB 갱신 등).

### 발생 빈도 (2026-11-30 ~ 2026-12-13, develop 대상 CI 포함)

- 14일 기준 실패 4회 / 통과 1,660회 (실패율 0.2%), PR 4개, 같은 엔진·TC 커밋 혼재 묶음 1건
- 보관된 2026-10-14 이후 기록 중 실패 5회(2026-10-22 PR #7837 포함) / 통과 약 2,800회

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/48702706542 (PR #9071, shard 43, 2026-12-11)
- https://github.com/CUBRID/cubrid/actions/runs/48435251227 (PR #9108, shard 39, 2026-12-10)
- https://github.com/CUBRID/cubrid/actions/runs/47966329215 (PR #8886, shard 20, 2026-12-08)
- https://github.com/CUBRID/cubrid/actions/runs/47530317006 (PR #8672, shard 04, 2026-12-05)

### ANALYSIS 확인 사항

- 실패할 때 `output4.log`에서 `2(...)` 줄이 세 번 나오는 위치는 어디인가? 로컬에서 4번 검사를 반복 실행하며 `output4.log`를 보존해, 첫 `;k`에서 백그라운드 세션이 없거나 인덱스가 달라진 경우인지, `;k 2` 뒤의 `;k`에 종료된 트랜잭션이 남은 경우인지 가린다.
- `;k 2`가 트랜잭션 종료를 요청만 하고 바로 돌아오는 것이 정상 동작인가? 정상이라면 TC가 종료 완료를 기다리거나 다시 조회해야 하고, 아니라면 csql `;k` 결함으로 나누고 QA Scenario를 Required로 바꾼다.
- TC 쪽 해결 후보: `sh a.sh &` 뒤에 백그라운드 세션이 `;k` 목록에 나타날 때까지 기다리고, `;k 2` 뒤의 확인도 대상 트랜잭션이 사라질 때까지 재시도한다. 줄 수 대신 트랜잭션 인덱스와 프로그램 이름을 함께 확인하는 방법도 검토한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- 중복 검색 결과: _enhance_csql03의 간헐 실패를 다루는 열린 이슈 없음
