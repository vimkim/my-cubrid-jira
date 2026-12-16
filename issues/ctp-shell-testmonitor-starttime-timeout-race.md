# [CTP][shell] TestMonitor.resolveTimeout의 startTime=-1 경합으로 정상 종료된 TC에 1200초 timeout이 오판되는 문제

**한 줄 요약**: CTP shell 실행기에서 `Test.runAll()`이 `synchronized (this)` 없이 `startTime = -1`을 기록하는 사이 `TestMonitor.resolveTimeout()`이 `test.startTime`을 여러 번 읽어 epoch seconds 기준 경과 시간으로 계산하고, 정상 종료된 TC에 `NOK timeout`을 오판하는 경합 결함을 수정한다.

## Issue Triage

**이슈 수행 목적**: `TestMonitor.resolveTimeout()`이 `Test.runAll()`의 케이스 전환·종료 시점과 경합해 정상 동작 중인 TC나 방금 종료된 TC를 1200초 timeout으로 잘못 판정·강제 종료하지 않도록 스레드 동기화 경계를 바로잡는다.

**이슈 수행 이유**: 2026-12-02 PR #8837 shell CI(run 46894622520, shard 18)에서 28초 만에 모든 하위 검증을 통과한 `bug_bts_6428.sh`에 `[RESOLVE] 1200 timeout detected (actual: 1796229470 seconds)`가 기록되며 `NOK timeout`으로 실패했고, 2026-12-05 `develop` run 47535943006 shard 48의 `bug_bts_8270.sh`(108초 실행, `actual: 1796489432 seconds`)에서도 같은 오판이 재발했다.

**영향**: 정상 TC가 무작위 시점에 `NOK timeout`으로 실패하고 `isTimeOut = true`가 설정되어 CTP retry 대상에서도 제외(`Test.java` `Dispatch.getInstance().complete(...)`)되므로, PR 및 `develop` CI가 불필요하게 실패하고 재실행 비용이 발생한다. 경합 시점에 워커가 다음 케이스로 넘어간 상태라면 후속 케이스의 프로세스까지 정리할 위험이 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 `Test.startTime` 및 케이스 메타데이터의 동기화 범위와 재발 방지 방안을 결정한다.

---

## Description

### 증상 및 발생 사례

1. **PR #8837 shell run `46894622520` shard 18 (2026-12-02, `shell/_06_issues/_12_2h/bug_bts_6428/cases/bug_bts_6428.sh`)**
   - Link: `https://github.com/CUBRID/cubrid/actions/runs/46894622520`
   - TC 자체 실행 시간은 28초였고 두 하위 체크 모두 `OK`였으며 `TEST STOP`까지 정상 진행됐으나, JUnit 결과에 `<error type="Timeout" message="timeout">`과 ` : NOK timeout`이 추가됐다.
   - `monitor_local.log`에 `[RESOLVE] 1200 timeout detected (actual: 1796229470 seconds)`가 기록됐다. `1796229470`은 해당 시점의 Unix epoch seconds(`endTime - (-1)`)다.
   - 동일 엔진 커밋(`632bb59a78`)과 동일 TC 커밋(`c6092102c7`)으로 재실행한 run `48235403524`(`https://github.com/CUBRID/cubrid/actions/runs/48235403524`)에서는 32초 만에 `PASS`했다.
2. **`develop` shell run `47535943006` shard 48 (2026-12-05, `shell/_06_issues/_12_2h/bug_bts_8270/cases/bug_bts_8270.sh`)**
   - Link: `https://github.com/CUBRID/cubrid/actions/runs/47535943006`
   - 실행 시간 108초에 동일한 오판(`actual: 1796489432 seconds`)으로 `ERROR`/`NOK timeout`이 발생했다.

### 코드 상 경합 경로 (`CUBRID/cubrid-testtools` `develop`)

`CTP/shell/src/com/navercorp/cubridqa/shell/main/TestMonitor.java`와 `Test.java`(`develop` `01c8d8f` 기준)를 확인하면 다음과 같은 락 불일치가 있다.

1. `TestMonitor.resolveTimeout()`(`TestMonitor.java:215-252`)은 `synchronized (test)` 안에서 `test.startTime`을 네 번 나누어 읽는다.
   - `if (testCaseTimeout < 0 || test.startTime <= 0) return;` (`:216`)
   - `if (endTime - test.startTime < testCaseTimeout * 1000) return;` (`:221`)
   - `elapse_time = (endTime - test.startTime) / 1000;` (`:225`)
   - `detectedStartTime = test.startTime;` (`:230`)
2. 반면 워커 스레드 `Test.runAll()`(`Test.java:124-149, 224`)과 `Test.close()`(`Test.java:391`)는 `startTime = System.currentTimeMillis()`, `startTime = -1`, 그리고 케이스 메타데이터(`testCaseFullName`, `resultItemList.clear()`, `isTimeOut = false`, `timeoutCleanupDone = false`, `testCaseSuccess = true`)를 **`synchronized (this)` 없이** 직접 변경한다.
3. 따라서 `TestMonitor`가 `:216` 가드(`test.startTime <= 0`)를 통과한 직후 워커 스레드가 `finally` 블록(`:224`)에서 `startTime = -1`을 대입하면, 이어지는 `:221`·`:225` 읽기가 `-1`을 보게 되어 `endTime - (-1)`이 약 17.96억 초로 계산되고 1200초 timeout으로 오판된다.

### ANALYSIS 확인 사항

- `Test.runAll()`·`Test.close()`에서 `startTime`과 케이스 전환 상태(`testCaseFullName`, `testCaseDir`, `testCaseName`, `isTimeOut`, `timeoutCleanupDone`, `testCaseSuccess`)를 변경할 때 `synchronized (this)`로 보호하거나, `resolveTimeout()`이 `test.startTime`을 로컬 변수에 한 번만 스냅샷해 검사·계산하도록 바꾸는 방안 검토
- `TestMonitor`가 cleanup 직전/직후 케이스 전환과 겹칠 때 후속 케이스의 프로세스를 종료하지 않도록 케이스 식별자/세대 번호(`detectedStartTime` 등) 검증 강화 여부 확인
- 다른 CTP 모듈(`isolation/TestMonitor.java` 등)에도 동일 패턴(`test.startTime` 다중 읽기 및 비동기 갱신)이 있는지 점검

### 관련 이슈

- `CUBRIDQA-1599`: Kill the timed-out test case process tree so the worker is freed
- `CUBRIDQA-1402`: Regression shell test 수행시 간헐적으로 hang이 발생합니다.
- `CBRD-28582`: 2026년 12월 develop CI TC health 추적 EPIC (`bug_bts_6428.sh` 관찰 근거)
