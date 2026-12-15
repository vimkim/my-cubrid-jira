# [TC][flaky] bug_bts_5342.sh: 자정(KST)을 넘겨 실행되면 아카이브 로그 삭제 간격 판정이 날짜를 버린 시각으로 계산되어 실패한다

`shell/_06_issues/_11_1h/bug_bts_5342/cases/bug_bts_5342.sh`

**한 줄 요약**: develop CI에서 `bug_bts_5342.sh`가 간헐 실패하는데, 실패 7건 중 6건이 TC가 00:00 KST를 넘겨 실행된 경우이고 모두 CASE 2의 아카이브 삭제 간격 판정에서 NOK가 났으므로, `_lginf` 시각에서 날짜를 버리고 계산하는 TC 판정 로직을 고칠 이슈다.

## Issue Triage

**이슈 수행 목적**: `bug_bts_5342.sh`가 실행 시각과 관계없이 같은 엔진·같은 TC 커밋에서 일관된 결과를 내게 하고, 자정과 무관한 실패(CASE 1 아카이브 미삭제 1건)가 엔진 동작인지 판정한다.

**이슈 수행 이유**: 최근 14일 develop 대상 CI에서 실패 6회 / 통과 1,400회(5개 PR, develop 브랜치 TC 실행 1건 포함)이며, 같은 엔진·같은 TC 커밋에서 통과와 실패가 함께 나온 strict flaky 묶음이 1건 있다. 2026-11-27 이후 실패 7건 중 6건은 TC 종료 시각이 00:00:18~00:02:53 KST(실행 시간 170~363초)로 자정을 넘겼고, 실패 판정은 모두 CASE 2의 삭제 간격 판정(12/13/14번, 이전 TC 버전에서는 7번)이다.

**영향**: 자정 무렵에 `test_shell` 스위트가 이 TC를 실행하는 PR CI와 develop CI가 엔진 변경과 무관하게 실패해 PR 작성자와 리뷰어가 재실행과 원인 확인을 반복한다. 엔진 결함 가능성은 자정과 무관한 1건(CASE 1)에 한정되며 근거가 아직 부족하다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### TC가 확인하는 내용

`log_max_archives=3`, `force_remove_log_archives=yes`에서 `remove_log_archive_interval_in_secs`가 아카이브 로그 삭제 시점을 지키는지 확인한다.

- CASE 1(`remove_log_archive_interval_in_secs=0`): 새 아카이브가 생길 때 가장 오래된 아카이브가 바로 지워지는지, 끝난 뒤 아카이브가 3개인지 확인한다.
- CASE 2(`remove_log_archive_interval_in_secs=60`): 아카이브가 3개로 줄어드는지 확인한 뒤, `5342_lginf`의 `ARCHIVE:`/`REMOVE:` 줄로 삭제 간격이 0~15초 또는 60~75초 안에 드는지 삭제마다 판정한다.

### 증상

CASE 2의 간격 계산은 `_lginf` 줄에서 세 번째 필드(시각)만 읽어 `date`로 epoch 초를 구한다.

```bash
op_type=`echo $line | awk '{print $5}'`
curr_ts=`echo $line | awk '{print $3}'`
curr_ts=`date --date=$curr_ts +%s`
```

엔진이 남기는 `_lginf` 줄의 형식은 `Time: mm/dd/yy HH:MM:SS.mmm - ARCHIVE: ...`이다(`src/transaction/log_comm.c`의 `log_dump_log_info ()`). 두 번째 필드인 날짜를 버리므로 `date`는 모든 줄을 "오늘" 날짜로 계산한다. 23:59대에 기록된 `ARCHIVE:`/`REMOVE:` 뒤에 00:00 이후 `REMOVE:`가 오면 간격이 약 -86,400초가 되어 범위를 벗어나고 `write_nok`가 된다.

자정을 넘긴 실패 실행의 예(run 48513708389, develop 브랜치 TC, 엔진 `e6e9ffa1db`)는 CASE 1과 CASE 2의 아카이브 수 판정까지 모두 통과하고 간격 판정 하나만 실패한다.

```text
bug_bts_5342-11 : OK
bug_bts_5342-12 : NOK
bug_bts_5342-13 : OK
bug_bts_5342-14 : OK
00:02:53----/home/cubrid-testcases-private-ex/shell/_06_issues/_11_1h/bug_bts_5342/cases--- time=355
[INFO] TEST STOP (Fri Dec 11 00:02:53 KST 2026)
```

| run | TC 종료(KST) | 실행 시간 | NOK 판정 | 엔진 |
|---|---|---|---|---|
| 47306477958 | 12-05 00:01:20 | 360초 | 13 | `7d1079641e` |
| 47797929999 | 12-08 00:00:18 | 354초 | 14 | `921bbad7d2` |
| 48013317046 | 12-09 00:02:17 | 363초 | 12 | `40e9a8e017` |
| 48513708389 | 12-11 00:02:53 | 355초 | 12 | `e6e9ffa1db` |
| 48735137305 | 12-12 00:02:09 | 362초 | 13 | `6f29299387` |
| 49436629099 | 12-15 10:34:31 | 428초 | 6, 7 (CASE 1) | `cf93582fa4` |

자정과 무관한 1건(run 49436629099, PR #9223)은 증상이 다르다. CASE 1에서 삽입이 다른 실행보다 약 2배 빨랐고(문장당 약 1.4초, 다른 실행은 약 2.6초), 5번째 삭제까지 통과한 뒤 `5342_lgar005`~`5342_lgar008` 4개가 남아 즉시 삭제 판정(6)과 아카이브 수 판정(7)이 실패했다.

### 발생 빈도 (2026-12-02 ~ 2026-12-16, develop 대상 CI)

- 실패 6회 / 통과 1,400회(실패율 0.4%), PR 5개와 develop 브랜치 TC 실행 1건
- 같은 엔진·같은 TC 커밋에서 통과와 실패가 함께 나온 묶음 1건
- 2026-11-27 run 45986138398(PR #8796, 이전 TC 버전)도 00:01:31 KST에 끝났고 CASE 2 간격 판정에서 실패했다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/48513708389 (shard 29, 2026-12-10, develop 브랜치 TC, 자정 통과)
- https://github.com/CUBRID/cubrid/actions/runs/48735137305 (PR #9173, shard 31, 2026-12-11, 자정 통과)
- https://github.com/CUBRID/cubrid/actions/runs/47797929999 (PR #9008, shard 30, 2026-12-07, 자정 통과)
- https://github.com/CUBRID/cubrid/actions/runs/49436629099 (PR #9223, shard 27, 2026-12-15, CASE 1 아카이브 미삭제)

### ANALYSIS 확인 사항

1. CASE 2 간격 계산이 `_lginf`의 날짜와 시각을 함께 쓰도록(예: `$2 $3`를 `date`에 전달) 고치면 자정을 넘긴 실행에서도 통과하는지 확인한다. CI 러너의 시간대(KST)와 `_lginf` 시각이 같은 로컬 시간인지도 함께 확인한다.
2. run 49436629099에서 `remove_log_archive_interval_in_secs=0`인데 `5342_lgar005`가 csql 종료 뒤 60초 동안 지워지지 않은 이유를 확인한다. 체크포인트나 vacuum이 아직 필요로 하는 아카이브라서 삭제를 미룬 정상 동작이면 TC 대기 조건을 고치고, 아니면 엔진 동작을 별도로 조사한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CUBRIDQA-1136: 불안정 TC 정리 작업. 이 TC는 2026-10-20 `cubrid-testcases-private-ex` PR #4427로 시간 의존 판정을 완화한 뒤 `_25_unstable`에서 되돌아왔다. 날짜를 버리는 간격 계산은 그 수정 범위 밖이다.
- CBRD-21941(Closed, 2018): `remove_log_archive_interval_in_secs` 동작 회귀. 이 TC가 지키는 기능의 원래 이슈다.
