# [TC][flaky] cbrd_27099.sh: 원격 DML이 페이지 래치 대기 시간 초과로 실패해 커밋 직후 가시성 검사가 NOK가 된다

`shell/_06_issues/_26_2h/cbrd_27099/cases/cbrd_27099.sh`

**한 줄 요약**: 2026-11-26에 추가된 cbrd_27099 TC가 develop CI에서 간헐적으로 실패하며, 실패할 때마다 dblink 원격 DML 한 문장이 `timed out waiting on READ/WRITE on page` 오류로 실패해 다음 조회의 행 수가 기대와 다르므로, 그 원인을 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: cbrd_27099가 같은 엔진, 같은 TC에서 안정적으로 통과하게 하고, 원격 DML의 페이지 래치 시간 초과가 TC 설정 때문인지 엔진 결함인지 판정한다.

**이슈 수행 이유**: TC가 추가된 뒤 6회 실패했다(통과 529회). 실패는 PR 5개에 흩어져 있고, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음이 2개다. 확인한 실패 4회 모두 페이지 래치 시간 초과 오류가 함께 나왔다.

**영향**: 무관한 PR의 CI가 이 TC로 실패해 재실행이나 조사가 필요하다. 이 TC는 CBRD-27099(원격 DML 커밋 직후 가시성)의 회귀 방지용이므로, 실패가 가시성 회귀처럼 보여 판정을 흐린다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

로컬 DB와 원격 DB 2개를 만들고, dblink로 원격 테이블에 DML을 실행한 직후 같은 세션과 새 세션에서 행 수를 확인한다(case 1~6). case 6을 위해 TC 시작 시 `cubrid.conf`의 `[@db27099_remote]` 절에 `lock_timeout=0`을 넣으므로, 원격 DB의 모든 세션이 lock 대기 없이 즉시 실패하는 설정으로 전체 case가 실행된다.

### 증상

case 3 또는 case 5에서 원격 DML 한 문장이 페이지 래치 시간 초과로 실패하고, 이어지는 카운트가 기대와 다르다.

```
cbrd_27099-3 : NOK case3: visibility gap 1 / 10
run 5: missing UPD:3(same session)
ERROR: dblink - Your transaction (index 1, DBA@...|24143) timed out waiting on READ on page 0|4673. You are waiting for user(s) (null) to release the page lock.
  'UPD:0'
```

```
cbrd_27099-5 : NOK case5: gap in 1 / 40 runs
session 1 run 8: missing CNT:3
ERROR: Your transaction (index 3, DBA@...|39171) timed out waiting on READ on page 1|705. You are waiting for user(s) (null) to release the page lock.
```

나머지 1회(run 46010498712)는 보관된 결과 파일에 실패 내용이 남아 있지 않다.

### 발생 빈도 (2026-11-26 ~ 2026-12-02, develop 대상 CI)

- 실패 6회(실행 5개) / PR 5개, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 2개

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46346008094 (PR 8620, shard 26, 2026-11-30, case 3, WRITE 래치)
- https://github.com/CUBRID/cubrid/actions/runs/45939641721 (PR 8789, shard 33, 2026-11-27, case 3)
- https://github.com/CUBRID/cubrid/actions/runs/45769044663 (PR 7374, shard 32, 2026-11-26, case 5)

### ANALYSIS 확인 사항

- `lock_timeout=0`인 세션은 페이지 래치 대기도 즉시 시간 초과로 끝나는가? CBRD-28171 본문은 lock timeout 0 세션의 래치 승격 대기가 0ms 만에 시간 초과로 끝난다고 설명한다. 그렇다면 원격 DB 전체에 건 `lock_timeout=0`이 case 1~5의 순간적인 래치 경합(2PC 데몬, vacuum 등)도 실패로 만든다. 이 경우 TC에서 `lock_timeout=0`을 case 6 범위로만 적용하는 것이 해결 후보다.
- 오류의 래치 보유자가 `(null)`로 나온다. 실제 보유자가 없는 래치(CBRD-27739, CBRD-28163 계열)인지, 정상 보유자가 있는 짧은 경합인지 확인해야 한다.

### 관련 이슈

- CBRD-27099: 이 TC가 지키는 원 이슈(원격 DML 커밋 직후 가시성).
- CBRD-28171 (Develop): lock timeout 0 세션의 래치 승격 시간 초과 경로.
- CBRD-28163 (Resolved), CBRD-27739 (Resolved): 래치 시간 초과 뒤 READ 래치 대기가 막히는 결함.
