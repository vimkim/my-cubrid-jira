# [TC][flaky] bug_bts_7456_1.sh: 고정 sleep 뒤 csql 잔존 판정이 간헐적으로 Failed가 되어 Locks Check Test 하나가 NOK가 된다

`shell/_06_issues/_12_2h/bug_bts_7456_1/cases/bug_bts_7456_1.sh`

**한 줄 요약**: develop CI의 bug_bts_7456_1 TC가 드물게 실패하며, 실패할 때마다 잠금 시나리오 6개 중 하나(Test 2 또는 Test 4)에서 고정 sleep 뒤에도 csql 프로세스가 남아 있다고 판정되는데, 이 판정 함수(`get_process_status`)가 CBRD-28589·CBRD-28597에서 오판이 확인된 것과 같은 `ps ... | grep $PID` 방식이므로, 실패 원인이 판정 결함인지 실제 잠금 대기인지 가릴 이슈다.

## Issue Triage

**이슈 수행 목적**: bug_bts_7456_1이 같은 엔진, 같은 TC에서 일관되게 통과하게 하고, csql이 남아 있다는 판정이 실제 잠금 대기인지 TC 판정 결함인지 가린다.

**이슈 수행 이유**: 최근 14일(2026-11-25 ~ 2026-12-09) 동안 PR 2개에서 2회 실패했다(통과 1,976회, 실패율 0.1%). 같은 엔진·TC 커밋(`b6efbf2100`, TC `72f03e6a88`)에서 run 46898443127은 실패하고 run 47006995095는 통과한 묶음이 1개이며, 엔진 `9c2864fbe5`도 실패한 run 48035724197 뒤에 run 48202586000에서 통과했다. 보관된 2026-10-14 이후 기록(2,338건)에서는 4건이 실패했고, 서로 다른 PR 4개·엔진 커밋 4개·러너 파드 4개에서 났다.

**영향**: 무관한 PR의 CI가 이 TC 하나로 실패해 재실행이나 조사가 필요하다. 실제로 insert가 불필요한 잠금 대기에 걸린 것이라면 insert_execution_mode=31의 잠금 동작 결함일 수 있어, 거짓 NOK와 실제 회귀를 구분할 수 없는 상태다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

`insert_execution_mode=31`로 서버를 띄운 뒤 `locks_check.sh`가 잠금 시나리오 6개(Locks Check Test 1~6)를 차례로 실행한다. 시나리오마다 csql 세션을 백그라운드로 띄우고, 고정 시간(4~7초) sleep한 뒤 `get_process_status`로 대상 csql이 이미 끝났는지 본다. 남아 있으면 `Locks Check Test N Failed, ...`를 출력하고, 정답 파일 `answer/i1.a`와 다르므로 NOK가 된다. 검사 호출은 시나리오 4에서 2회, 나머지에서 1회씩 모두 7회다.

`get_process_status`는 다음과 같이 판정한다(testcases-private-ex develop `0ab1605bf` `locks_check.sh` 9행).

```text
count=$(ps -u $user x | grep -v grep | grep $1 | wc -l)
```

PID 숫자가 `ps` 줄의 어느 위치에 있든 맞으면 프로세스가 남은 것으로 센다.

### 증상

네 번의 실패는 모두 같은 형태로 `Locks Check Test 2` 또는 `Test 4`의 한 줄만 `Succeeded` 대신 `Failed`로 출력됐고, 나머지 시나리오는 모두 `Succeeded`였다. 실패한 샤드에서 실패한 TC는 이 TC 하나뿐이다.

```text
bug_bts_7456_1-1 : NOK
diff i1.r answer/i1.a failed
Locks Check Test 4 Started                                  Locks Check Test 4 Started
Locks Check Test 4 Failed, 0, 1                           | Locks Check Test 4 Succeeded
Locks Check Test 4 Stopped                                  Locks Check Test 4 Stopped
```

| run | PR | shard | 엔진 | 실패한 검사 |
|---|---|---|---|---|
| 40790443040 (2026-10-29) | 8261 | 23 | `b65c0e052a` | Test 4 Failed, 1, 0 |
| 44268660159 (2026-11-18) | 7566 | 05 | `3a8dc152cc` | Test 4 Failed, 0, 1 |
| 46898443127 (2026-12-02) | 8878 | 26 | `b6efbf2100` | Test 2 Failed, 1 |
| 48035724197 (2026-12-08) | 9038 | 03 | `9c2864fbe5` | Test 4 Failed, 0, 1 |

- PR 8878은 cubridmanager 서브모듈만 갱신하는 PR이라 엔진 코드를 바꾸지 않았다. 그 PR에서도 같은 형태로 실패했으므로 특정 PR의 엔진 변경으로 설명되지 않는다.
- 실패한 실행의 TC 소요 시간은 57.1~57.6초로 통과 실행의 중앙값(57.2초, 범위 56.2~62.1초)과 같다. 러너가 통째로 멈춘 흔적은 없다. 다만 잠금 대기로 막힌 csql도 시나리오의 마지막 `sleep` 안에 끝나므로, 소요 시간만으로 실제 잠금 대기와 판정 오류를 가릴 수는 없다.
- 실패 출력에는 검사한 PID와 `ps` 결과가 남지 않는다. 그래서 CI 기록만으로는 원인을 확정할 수 없다.

### 발생 빈도 (2026-11-25 ~ 2026-12-09, develop 대상 CI)

- 14일 기준 실패 2회 / 통과 1,976회 (실패율 0.1%), PR 2개, 같은 엔진·TC 커밋 혼재 묶음 1건(`b6efbf2100`)
- 보관된 2026-10-14 이후 기록 2,338건 중 실패 4건(0.17%), PR 4개
- 실행당 검사 7회로 나눈 호출당 실패율은 약 0.024%다. CBRD-28597 분석의 code_coverage/2는 같은 함수로 실행당 검사 16회에 실패율 0.40%이므로 호출당 약 0.025%로, 거의 같다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/48035724197 (PR #9038, shard 03, 2026-12-08)
- https://github.com/CUBRID/cubrid/actions/runs/46898443127 (PR #8878, shard 26, 2026-12-02)
- https://github.com/CUBRID/cubrid/actions/runs/44268660159 (PR #7566, shard 05, 2026-11-18)

### ANALYSIS 확인 사항

- 실패 때 검사 대상 csql은 이미 끝났는데 `grep $PID`가 다른 프로세스 줄을 센 것은 아닌가? CBRD-28589·CBRD-28597 분석에서는 CI 파드의 CTP `tee`가 `.output_<날짜+epoch>.log` 인자에 PID 숫자를 담아 거짓 양성이 났고, 이 TC의 `get_process_status`는 수정 전 code_coverage/2와 같은 본문이다. 호출당 실패율이 code_coverage/2와 같은 것도 이 가설과 맞다. 다만 이 TC는 PID와 `ps` 결과를 남기지 않아 확정하지 못했다.
- 실제로 csql이 끝나지 않은 것이라면 원인은 무엇인가? 잠금 대기라면 insert_execution_mode=31에서 기대하는 비차단 동작이 깨진 것이므로 엔진 이슈로 나눠야 한다. 느린 실행이라면 검사 여유가 가장 짧은 Test 5(세션 2의 insert 3초 뒤 4초에 검사, 여유 1초)에서 실패가 나야 하는데, 지금까지 실패한 검사는 여유가 4초인 Test 4와 2초인 Test 2뿐이다.
- TC 쪽 해결 후보: code_coverage/2와 같이 `ps -o stat= -p $1 | grep -v Z`로 해당 PID만 확인하고 좀비는 제외한다. 실패 때 검사한 PID, `ps` 결과, `cubrid lockdb` 출력을 남겨 다음 실패에서 원인을 가릴 수 있게 한다. 고정 sleep에는 이유 주석을 단다.
- 같은 `get_process_status`(수정 전 방식)를 쓰는 형제 TC가 남아 있다(bug_bts_7456_3의 `lock_validation.sh`, isolation_rules의 `Non_RR_Reads.sh` 등). 같은 PR에서 함께 고칠지 범위를 정한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CBRD-28597: `[TC][flaky] code_coverage/2.sh` 같은 `get_process_status` 판정 결함을 `ps -o stat= -p`로 고친 이슈. 분석 코멘트가 bug_bts_7456_1을 별도 이슈로 정리할 형제 TC로 지목했다.
- CBRD-28589: `[TC][flaky] cbrd_23768.sh` PID 부분 문자열 grep이 CTP `tee` 인자와 맞아 잠금 경합으로 오판한 이슈
- 중복 검색 결과: bug_bts_7456_1 전용 추적 이슈 없음
