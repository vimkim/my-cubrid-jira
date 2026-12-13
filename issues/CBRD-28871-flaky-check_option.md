# [TC][flaky] check_option.sh: unloaddb fetcher와 ALTER를 함께 돌리는 케이스 62가 rc 파일 수정 시각 비교에서 간헐적으로 NOK가 된다

`shell/_39_fig_cake/cbrd_25282/check_option/cases/check_option.sh`

**한 줄 요약**: CBRD-28240에서 추가된 check_option.sh 케이스 62(unloaddb fetcher 실행 중 ALTER TABLE ADD COLUMN)가, unload와 DDL이 모두 정상으로 끝났는데도 마지막 순서 검사(`ddl_tbl_d*.rc -nt dd.rc`)에서 간헐적으로 NOK가 되는 문제다.

## Issue Triage

**이슈 수행 목적**: 케이스 62가 같은 엔진·같은 TC에서 항상 같은 판정을 내게 하고, 이 실패가 TC 검사 방식의 경쟁 조건인지 엔진의 잠금 해제 시점 문제인지 판정한다.

**이슈 수행 이유**: CBRD-28240 TC 변경(cubrid-testcases-private-ex `00169116b`)과 엔진 변경(cubrid `6b00f460e6`)이 모두 들어간 CI 실행에서 2026-12-09 ~ 2026-12-13에 케이스 62만 NOK인 실패가 8회, 통과가 421회 있었다(약 1.9%). 실패는 서로 다른 PR 6개와 develop 수동 실행 2회에서 나왔고, 실패한 shard에서 다른 TC는 함께 실패하지 않았다. PR #9058에서는 실패한 실행과 같은 엔진·TC 커밋으로 다시 돌린 실행이 통과했다.

**영향**: shell 스위트를 실행하는 PR 약 50번에 한 번꼴로 이 TC가 실패해, PR 작성자와 리뷰어가 무관한 실패를 확인하고 재실행해야 한다. 실패한 실행의 로그에서는 unload 행 수, 종료 코드, DDL 대기 여부가 모두 정상이므로, 지금까지 관측된 범위에서는 제품 결함 증거는 없다. 다만 순서 검사가 실제로 잡으려던 것(DDL이 unload가 끝날 때까지 기다렸는지)이 엔진 쪽에서 어긋난 것인지는 ANALYSIS에서 확인해야 한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 증상

케이스 62(`run_fetcher_ddl alter`)는 unloaddb(`-t 32 --use-request-pages=1`)가 첫 클래스를 내리기 시작한 뒤 `tbl_d1`, `tbl_d2`에 `ALTER TABLE ... ADD COLUMN`을 보내고, 다음을 차례로 검사한다.

1. DDL이 SCH_M 잠금을 기다리는 모습이 lockdb에 보였다.
2. unloaddb와 두 DDL의 종료 코드가 0이고 `dd.err`가 비었다.
3. 두 클래스 모두 1,000,000행이 unload됐다.
4. 두 클래스 모두 fetcher가 2개 이상이었다.
5. DDL의 종료 코드 파일 중 하나 이상이 unloaddb의 종료 코드 파일보다 나중에 수정됐다(`[ ddl_tbl_d1.rc -nt dd.rc -o ddl_tbl_d2.rc -nt dd.rc ]`).

실패한 8회 모두 1~4는 통과하고 5에서만 `ok=0`이 됐다. 케이스 63(`CREATE INDEX`)은 모든 실행에서 OK였다. 다음은 develop 수동 실행(run 49127598463, shell shard 03, 엔진 `8ce528865c`)의 실행 추적 발췌다.

```text
+ grep -qE 'Total mode of waiters = +SCH_M_LOCK|Blocked_mode = +SCH_M_LOCK' lock_alter.log
+ wait_until 300 eval '[ -f dd.rc -a -f ddl_tbl_d1.rc -a -f ddl_tbl_d2.rc ]'
...
+ echo 0
+ echo 0
+ echo 0
...
+ '[' 0 = 0 -a '!' -s dd.err ']'
+ '[' 0 = 0 -a 0 = 0 ']'
++ grep -cE 'dba\.tbl_d[12] +\| +1000000 ' dd/db25282_unloaddb.log
+ '[' 2 -eq 2 ']'
++ grep -c 'fetchers= [2-8]' dd.out
+ '[' 2 -eq 2 ']'
+ '[' ddl_tbl_d1.rc -nt dd.rc -o ddl_tbl_d2.rc -nt dd.rc ']'
+ ok=0
check_option-62 : NOK fetchers and DDL (alter) on a class not unloaded yet: a hang, an error, or rows missing
```

이 실행에서 세 종료 코드 파일(`dd.rc`, `ddl_tbl_d1.rc`, `ddl_tbl_d2.rc`)은 같은 1초 대기 구간 안에서 함께 기록됐다. 실패한 실행의 TC 소요 시간은 약 14.7~15.0분으로 통과한 실행의 범위 안이며, 300초 hang 경계에 걸린 실행은 없다.

### 원인 추정 (확인 필요)

검사 5는 "DDL이 unload의 종료를 기다렸다"를 종료 코드 파일의 수정 시각 순서로 확인한다. 그러나 DDL이 기다리는 대상은 unloaddb 트랜잭션이 잡은 잠금이고, `dd.rc`는 unloaddb 프로세스가 끝난 뒤 셸이 쓴다. unloaddb가 트랜잭션을 끝내 잠금을 푼 뒤 프로세스 종료까지 걸리는 시간이, DDL이 끝나고 csql이 종료되는 시간보다 길면 DDL 쪽 파일이 먼저 기록되거나 같은 시각으로 기록될 수 있다. 이 경우 실제 순서는 맞아도 검사 5가 실패한다. 검사 1이 이미 DDL의 대기를 확인했으므로, 실패한 실행에서도 DDL은 unload와 겹쳤다.

### 발생 빈도 (2026-11-30 ~ 2026-12-13, develop 대상 CI)

- 케이스 62만 NOK인 실패: 8회 (PR #9097, #9037, #8913, #9058, #9163, #9196, develop 수동 실행 2회). 같은 조건(CBRD-28240 TC·엔진 변경 포함)의 통과는 421회다.
- 동일 엔진·TC 커밋에서 통과와 실패가 섞인 묶음: PR #9058 1건 (run 48724787017 실패, run 48804667383 통과).
- 실패한 shard: 01 4회, 03 3회, 02 1회. 각 실패 shard에서 함께 실패한 다른 TC는 없다.
- 같은 기간 이 TC의 다른 실패 10회는 이 이슈와 원인이 다르다.
  - 9회는 CBRD-28240의 TC 변경과 엔진 변경 중 한쪽만 들어간 PR 실행에서, 케이스 1, 17~27, 38~63 등이 한꺼번에 NOK가 된 경우다. PR 브랜치를 develop 위로 갱신하면 해결된다.
  - 1회(2026-12-03, develop 수동 실행)는 CBRD-28240 이전 TC에서 케이스 29(`enhanced-estimates` 결과 비교)만 NOK였다. 이후 다시 나오지 않았다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/49127598463 (develop 수동 실행, shell shard 03, 2026-12-13)
- https://github.com/CUBRID/cubrid/actions/runs/48336706054 (develop 수동 실행, shell shard 03, 2026-12-10)
- https://github.com/CUBRID/cubrid/actions/runs/48811206614 (PR #9196, shell shard 01, 2026-12-11)
- https://github.com/CUBRID/cubrid/actions/runs/48724787017 (PR #9058, shell shard 03, 2026-12-11; 같은 엔진·TC 커밋의 run 48804667383은 통과)

### ANALYSIS 확인 사항

- unloaddb가 클래스 잠금을 푸는 시점(트랜잭션 종료)과 프로세스가 끝나는 시점 사이에 어떤 작업이 남는지, 그 사이에 DDL이 먼저 끝날 수 있는지 확인한다.
- 그렇다면 검사 5는 TC의 경쟁 조건이다. DDL의 대기 여부는 검사 1(lockdb의 SCH_M 대기)로 이미 확인되므로, 검사 5를 빼거나 잠금 해제 시점에 맞는 다른 근거로 바꿀지 정한다.
- 반대로 unloaddb가 일부 클래스의 잠금을 unload 도중에 먼저 푸는 경우가 있다면, TC 주석("the main client holds SCH_S on every class to the end")과 다른 엔진 동작이므로 CBRD-28240 담당자와 기대 동작을 확인한다.
- 케이스 63(`CREATE INDEX`)이 같은 검사에서 한 번도 실패하지 않은 이유(인덱스 생성이 1,000,000행 두 개를 처리하느라 항상 늦게 끝나는지)를 확인한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CBRD-28240: unloaddb fetch 성능 개선. 케이스 62·63과 multi-fetcher 동작을 추가했다 (Resolved)
- 중복 검색 결과 check_option.sh 케이스 62의 간헐 실패를 다루는 기존 이슈는 없다.
