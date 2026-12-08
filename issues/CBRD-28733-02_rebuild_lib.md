# [TC][flaky] 02_rebuild_lib.sh: 백그라운드 backupdb 대기 루프의 PID grep 결함으로 비교와 복구가 경쟁 상태로 실패한다

`shell/_30_banana_qa/issue_5765_timezone_support/01_backup_restore/02_rebuild_lib/cases/02_rebuild_lib.sh`

**한 줄 요약**: develop CI의 02_rebuild_lib TC가 간헐적으로 실패하며, PR #8938 실패 로그에서 `ps ux | grep $pid | grep -v grep | wc -l` 결과가 `2`로 나와 `backupdb -S` 대기 루프가 즉시 빠져나가면서 빈 `backup2.log` 비교와 `before_lgat` 볼륨 점유 실패가 연쇄 발생했으므로, TC의 프로세스 대기 로직을 바로잡을 이슈다.

## Issue Triage

**이슈 수행 목적**: 02_rebuild_lib의 백그라운드 `cubrid backupdb` 대기 루프가 다른 프로세스나 하위 프로세스 줄 매칭으로 조기 종료하지 않게 고쳐, 같은 엔진·같은 TC에서 일관되게 통과하도록 만든다.

**이슈 수행 이유**: 최근 14일 기준 1,849회 통과 중 3회 실패했고(실패율 0.2%, 모두 최근 72시간 내 발생), PR #8938에서 같은 엔진·TC 커밋(`51750a8255`)의 재실행은 통과했다. 특히 CBRD-28589 분석 및 QA 검토에서도 `02_rebuild_lib`이 같은 `ps ... | grep $pid` 패턴을 쓰는 형제 TC로 지목되었으며, 2026-12-06 실패 실행에서 실제 오작동이 확인되었다. (별개로 PR #8052의 2회 실패는 `checkdb` 단계 `vacuum_check_not_vacuumed_rec_header` 코어로, 이 TC 대기 루프 결함과 별도 증상이다.)

**영향**: 무관한 PR의 CI가 `backup2.log`·`restore1.log` 경쟁 상태로 간헐 실패해 재실행 비용이 발생한다. 동일 TC 내 98~118행의 온라인 `backupdb` 대기 루프도 같은 `cnt -eq 1` 조건을 쓰고 있어 환경에 따라 동일 오판이 재발할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

타임존 데이터를 수정해 `make_tz`로 재빌드한 뒤 다음 순서로 백업·복구 차단 및 복구 후 일관성을 검증한다.

1. `cubrid backupdb $dbname1 > backup1.log 2>&1 &`를 띄우고 `for ((i=0;i<30;i++))` 안에서 `cnt=\`ps ux | grep $pid | grep -v grep | wc -l\``가 `1`일 때만 `sleep 1`, 아니면 `break` 한다.
2. `cubrid server stop $dbname1` 후 `cubrid backupdb $dbname1 -S > backup2.log 2>&1 &`를 띄우고 동일한 `cnt -eq 1` 루프로 완료를 기다린다(132~149행).
3. `backup1.log`, `backup2.log`를 정답과 비교하고, `rm $dbname1` 뒤 `cubrid restoredb $dbname1` 결과(`restore1.log`)를 확인한다. 이후 원본 타임존 복구 뒤 `restoredb` 및 `checkdb`를 수행한다.

### 증상

1) **TC 대기 루프 결함 (PR #8938, run 47629059345, 2026-12-06)**

`cubrid backupdb before -S`(`pid=61206`) 직후 첫 반복(`i=0`)에서 `ps ux | grep 61206 | grep -v grep | wc -l`의 `cnt`가 `2`로 나와 `[ "$cnt" -eq 1 ]`이 거짓이 되며 즉시 `break` 했다. 백업 프로세스(61224)가 끝날 때까지 기다리지 않고 바로 비교·삭제·복구로 넘어가 5번(`backup2.log`가 아직 빔)과 6번(`before_lgat`가 아직 사용 중) 검증이 연쇄 실패했다.

```text
+ pid=61206
+ cubrid backupdb before -S
+ (( i=0 ))
++ ps ux
++ grep 61206
++ grep -v grep
++ wc -l
+ cnt=2
+ '[' 2 -eq 1 ']'
+ break
...
02_rebuild_lib-5 : NOK
diff backup2.log answer/backup2.answer failed
							      >	Unable to restart/initialize the database server. Incompatibl
02_rebuild_lib-6 : NOK
diff restore1.log answer/restore.answer failed
Unable to restart/initialize the database server. Unable to mount disk volume ".../before_lgat". The database ".../before", to which the disk volume belongs, is in use by user root on process 61224 ... |	Unable to restart/initialize the database server. Incompatibl
```

2) **별도 PR 전용 실패 참고 (PR #8052, run 47653296428·47671796379, 2026-12-06)**

`feature/CBRD-27508-parallel-applylogdb-writeset` 브랜치 PR #8052의 2개 실행에서는 `02_rebuild_lib-1`~`11`과 `13`은 모두 통과했으나, `02_rebuild_lib-12`(`cubrid checkdb before`)에서 `Core dumped in vacuum_check_not_vacuumed_rec_header at src/query/vacuum.c:7860` 코어가 발생했다. 이는 위 대기 루프 실패와는 다른 증상이다.

### 발생 빈도 (2026-11-24 ~ 2026-12-08, develop 대상 CI)

- 14일 기준 실패 3회 / 통과 1,849회 (실패율 0.2%), PR 2개(PR #8938 1회 + PR #8052 2회), 동일 엔진·TC 커밋 혼재 묶음 1건(PR #8938 `51750a8255`에서 1실패·1통과)
- PR 없는 `develop` 실행에서는 220회 모두 통과했다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/47629059345 (PR #8938, shard 20, 2026-12-06 — 대기 루프 `cnt=2` 조기 탈출)
- https://github.com/CUBRID/cubrid/actions/runs/47653296428 (PR #8052, shard 05, 2026-12-06 — `checkdb` 코어)
- https://github.com/CUBRID/cubrid/actions/runs/47671796379 (PR #8052, shard 05, 2026-12-06 — `checkdb` 코어)

### ANALYSIS 확인 사항

- `02_rebuild_lib.sh`의 두 백그라운드 `backupdb` 대기 루프(98~118행, 132~149행)에서 `ps ux | grep $pid`와 `[ "$cnt" -eq 1 ]` 대신, `wait $pid`(타임아웃 감시가 필요하면 `kill -0 $pid` 또는 `ps -o stat= -p $pid` 폴링 후 `wait`)를 쓰도록 고친다.
- Windows 미지원 정리 여부와 30초 타임아웃 `xkill_pid` 동작도 기존 TC 수정 규칙에 맞춰 함께 점검한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CBRD-28589: `[TC][flaky] cbrd_23768.sh` — 같은 `ps ... | grep $pid` 패턴 결함을 수정하고 `02_rebuild_lib`을 동일 패턴 형제 TC로 언급한 이슈 (`Resolved`)
- CBRD-28597: `[TC][flaky] code_coverage/2.sh` — 같은 패턴을 `ps -o stat= -p`로 수정한 이슈 (`Resolved`)
- 중복 검색 결과: `02_rebuild_lib` 전용 추적 이슈 없음
