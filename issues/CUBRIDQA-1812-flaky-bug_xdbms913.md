# [TC][flaky] bug_xdbms913.sh: restoredb 기준 시각과 같은 초에 커밋된 INSERT가 복구에 포함되어 행 수 검증이 20000으로 실패한다

`shell/_06_issues/_10_2h/bug_xdbms913/cases/bug_xdbms913.sh`

**한 줄 요약**: `bug_xdbms913.sh`는 `backuptime_lv3`를 초 단위로 기록한 직후 10000건 INSERT를 커밋하고 `restoredb --up-to-date=$backuptime_lv3`로 복구해 그 INSERT가 빠지기를 기대하는데, 실행이 빨라 커밋이 같은 초 안에 끝나면 엔진이 그 커밋까지 재생하므로 행 수가 20000이 되어 실패한다. 이 TC의 시각 경계 문제를 고칠 이슈다.

## Issue Triage

**이슈 수행 목적**: `bug_xdbms913.sh`가 실행 속도와 관계없이 같은 엔진·같은 TC에서 일관된 결과를 내게 한다.

**이슈 수행 이유**: 2026-12-07 ~ 2026-12-20 develop 대상 CI에서 실패 18회(실행 16개) / 통과 1,374회다. 실패는 PR 13개(draft PoC PR #7837 제외)에 걸쳐 있다. 같은 엔진 커밋에서 실패와 통과가 함께 나온 strict flaky 묶음이 PR 5개(#9329, #9169, #9317, #9324, #8983)에서 나왔다. 2026-12-07 ~ 12-14에는 실패가 1회였고, 2026-12-15 이후 실패가 15회로 늘었다. 보존된 실패 로그 17건은 모두 같은 단계(33번째 판정, TC 551행)에서 같은 값으로 실패했다.

**영향**: PR 작성자와 리뷰어가 엔진 변경과 무관한 `test_shell` 실패를 확인하고 재실행해야 한다. 엔진 결함을 가리키는 근거는 없다. 복구 종료 시각 비교(`log_recovery.c`)는 초 단위로 "기준 시각보다 늦은 커밋부터 제외"하는 동작이며, 오래전부터 바뀌지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### TC가 확인하는 내용

실패하는 시나리오(TC 511~551행)는 다음 순서로 진행한다.

1. 백그라운드 INSERT를 돌리면서 `backupdb -l 1`, `backupdb -l 2`를 받는다.
2. `backuptime_lv3=`date +%d-%m-%Y:%T``로 기준 시각을 초 단위로 기록한다.
3. 바로 이어서 `java CUBRID913i 50001 60000 pdb`로 10000건을 INSERT한다. 이 프로그램은 autocommit을 끄고 마지막에 한 번 커밋한다.
4. 서버를 멈추고 DB를 지운 뒤 `cubrid restoredb --up-to-date=$backuptime_lv3 pdb`로 복구한다.
5. `check_data_count 1 70000 pdb 10000`으로 3단계의 INSERT가 빠진 10000건을 기대한다.

다른 시나리오는 `date` 직후에 `sleep 3`을 두지만, 2단계와 3단계 사이에는 대기가 없다.

### 증상

실패한 실행은 모두 551행에서 행 수가 20000이다. `restoredb`에 넘긴 기준 시각은 `backuptime_lv3`와 같은 문자열이다.

```text
+ backuptime_lv3=18-12-2026:12:58:57
+ insert_data 50001 60000 pdb
...
+ cubrid restoredb --up-to-date=18-12-2026:12:58:57 pdb
...
+ all=20000
bug_xdbms913-33 : NOK check data count error, line 551
```

엔진은 커밋 레코드 시각(`time(NULL)`, 초 단위)이 `--up-to-date` 시각보다 늦을 때만 재생을 멈춘다(`difftime(stop_at, commit_time) < 0`). 3단계의 JVM 기동, 10000건 INSERT, 커밋이 2단계의 `date`와 같은 1초 안에 끝나면 이 커밋은 재생되어 10000 + 10000 = 20000이 된다. 서버 로그의 커밋 시각은 보존되지 않아, 같은 초에 겹쳤다는 판단은 TC 스크립트, 엔진 코드, 실패 로그를 함께 본 간접 근거다.

통과 실행의 일별 소요 시간 중앙값은 2026-12-07 ~ 12-12에 약 305초였고, 12-18에 282초, 12-19 ~ 12-20에 263초로 줄었다. 실패가 늘어난 시기와 겹친다.

### 발생 빈도 (2026-12-07 ~ 2026-12-20, develop 대상 CI)

- 실패 18회(실행 16개) / 통과 1,374회(실패율 약 1.3%), PR 13개(draft PoC PR #7837 제외)
- strict flaky 묶음 5건: PR #9329(엔진 `0331c02755`, 같은 run 재시도에서 통과), #9169(`c6a914c8ea`), #9317(`5a12873df1`), #9324(`e64c1db657`), #8983(`94999e4ae7`)
- TC 파일은 2022-04-07(`ba1b56a655`) 이후 바뀌지 않았다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/50219161066 (PR #9317, shard 48, 2026-12-18)
- https://github.com/CUBRID/cubrid/actions/runs/50359363207 (PR #8983, shard 47, 2026-12-18)
- https://github.com/CUBRID/cubrid/actions/runs/50065232000 (PR #9329, shard 48, 2026-12-17)

### ANALYSIS 확인 사항

1. `backuptime_lv3` 기록과 3단계 INSERT 사이에 대기(예: `sleep 2`)를 두어 커밋 시각이 항상 다음 초 이후가 되게 할지, 기준 시각을 다른 방식으로 정할지 결정한다.
2. 같은 TC의 다른 `--up-to-date` 시나리오에도 `date` 직후 쓰기가 이어지는 구간이 있는지 점검한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- 중복 검색(`CBRD`, `CUBRIDQA`)에서 이 TC의 간헐 실패를 다루는 이슈는 찾지 못했다.
