# [TC] shell 테스트케이스 cbrd_27139가 CI에서 gdb로 qo_plan_cmp를 호출하지 못해 모든 PR의 test_shell을 실패시킨다

**한 줄 요약**: 2026-12-02에 추가된 shell 테스트케이스 `cbrd_27139.sh`(CBRD-27139 수정 검증용)가 GitHub Actions CI에서 한 번도 통과하지 못하고, PR 변경과 관계없이 모든 develop 기반 PR의 `test_shell`을 실패로 만든다. 이 테스트케이스가 CI에서 판정을 낼 수 있게 고치거나, CI 환경을 맞춰야 한다.

## Issue Triage

**이슈 수행 목적**: `cbrd_27139.sh`가 GitHub Actions CI에서 `qo_plan_cmp`의 비용 동률 처리(CBRD-27139 수정)를 실제로 검사하고, 엔진이 맞으면 통과해야 한다. 그래서 develop 기반 PR의 `test_shell` 결과가 PR 자체의 변경을 반영해야 한다.

**이슈 수행 이유**: 이 테스트케이스는 csql을 gdb 아래에서 실행하고, `qo_plan_cmp`에 건 중단점에서 gdb가 `qo_plan_cmp`를 직접 호출해 비교 결과(`CASE` 줄)를 출력한다. CI에서는 22개 판정이 모두 `no CASE line` 또는 `no PROBE line`으로 NOK다. gdb 출력에는 매 실행마다 `PROBE ERROR Couldn't write extended state status: Bad address.`가 남는다. 2026-12-02 추가 이후 확인한 CI 실행 55회(약 40개 PR, 엔진 리비전 47개)에서 모두 실패했고 통과는 0회다. 실패한 PR의 변경 파일은 옵티마이저와 무관하므로, 결함은 엔진 변경이 아니라 테스트케이스 또는 CI 실행 환경 쪽으로 보인다(추론).

**영향**: develop 기반 PR의 `test_shell` 작업이 모두 실패로 끝난다. 재실행해도 결정적으로 다시 실패하므로, 개발자와 리뷰어는 PR마다 이 실패가 무관하다는 것을 직접 확인해야 하고, 같은 스위트에서 새로 생긴 실패를 놓칠 위험이 커진다. 또한 이 테스트케이스가 지키려는 CBRD-27139 수정(비용 동률의 대칭성)은 현재 CI에서 전혀 검증되지 않는다. 테스트케이스 결함인지 CI 환경(gdb, 컨테이너, CPU) 결함인지는 아직 정하지 못했다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 발생 상황

- 테스트케이스: `shell/_06_issues/_26_2h/cbrd_27139/cases/cbrd_27139.sh` (cubrid-testcases-private-ex). `3850df5d3`(PR #5205, 2026-12-02 13:10 KST)에서 추가되었다. 관측한 CI 실행의 테스트케이스 리비전은 `4ea3f8e814`다.
- 대표 CI 실행: CUBRID/cubrid PR #8838, GitHub Actions run [46888788379](https://github.com/CUBRID/cubrid/actions/runs/46888788379) attempt 1, `test_shell` shard 40, 엔진 `b486a531436ff6e6edcd4ff77561d288d10ad1e4`(develop `fc874e82ad` 기반), CI debug 빌드(`optdebug`).
- 같은 실패가 PR #8883, #8761, #8783, #8866, #8780, #8878, #8886, #8493, #8836, #8539, #8873, #8888, #8892, #8893, #8890, #8549, #8889, #8895, #8815, #8868 등 develop 기반 PR의 CI 실행에서 반복되었다. 첫 실패는 2026-12-02T05:05Z다.
- PR #8838의 변경 파일은 `src/storage/heap_file.c`, `src/transaction/locator_sr.c`, `unit_tests/oos/test_oos_server.cpp`뿐이고 `src/optimizer/query_planner.c`는 바뀌지 않았다.

### 테스트케이스 동작

`qo_plan_cmp`는 `src/optimizer/query_planner.c`의 `static` 함수다(develop `fc874e82ad` 기준 434행 선언, 9124행 정의). 비용 동률의 결과는 플랜 탐색 순서에 따라 달라지므로 질의 플랜만으로는 수정을 확인할 수 없다. 그래서 테스트케이스는 gdb python 스크립트로 다음을 한다.

1. `gdb -batch -nx -ex 'set breakpoint pending on' ... -x cases.py -ex run --args $CUBRID/bin/csql -C|-S -udba -i pair.input db27139`로 csql을 gdb 아래에서 실행한다.
2. `qo_plan_cmp`에 python `gdb.Breakpoint`를 건다. 중단점의 `stop()`에서 두 join 플랜의 비용 필드를 사례별 값으로 바꾸고, `gdb.parse_and_eval('(int) qo_plan_cmp ((QO_PLAN *) a, (QO_PLAN *) b)')`로 함수를 양쪽 순서로 직접 호출해 `CASE <n> <a vs b> <b vs a>`를 출력한다.
3. 사례 11은 다른 질의 묶음에서 최대 400개 플랜 쌍을 같은 방식으로 호출하고 종료 시 `PROBE pairs=<n> violations=<m>`을 출력한다.
4. client-server 모드(`-C`, 판정 1~11)와 standalone 모드(`-S`, 판정 12~22)에서 각각 실행한다.

`stop()` 안에서 `gdb.error`가 나면 `PROBE ERROR <메시지>`를 쓰고 넘어간다. `PROBE ERROR` 줄은 이 예외 처리에서만 출력된다.

### Actual Result

22개 판정이 모두 NOK다. client-server 사례 1의 메시지는 다음과 같다(다른 사례도 같은 모양이다. CI 결과는 한 줄로 저장되므로 읽기 쉽게 줄을 나눴다).

```
cbrd_27139-1 : NOK client-server case 1: no CASE line in the gdb output, which ends with:
Function "qo_plan_cmp" not defined.
Breakpoint 1 (qo_plan_cmp) pending.
[Thread debugging using libthread_db enabled]
Using host libthread_db library "/lib64/libthread_db.so.1".
PROBE ERROR Couldn't write extended state status: Bad address.
PROBE ERROR Couldn't write extended state status: Bad address.
PROBE ERROR Couldn't write extended state status: Bad address.
=== <Result of SELECT Command in Line 1> ===
  count(*)
======================
  5000
1 row selected. (0.060422 sec) Committed. (0.000018 sec)
[Inferior 1 (process 33089) exited normally]
```

사례 11(판정 11, 22)은 `no PROBE line in the gdb output`이고, 출력 끝에 같은 `PROBE ERROR Couldn't write extended state status: Bad address.`가 반복된다. 질의 자체는 정상 종료한다.

### Expected Result

엔진에 CBRD-27139 수정이 들어 있으면 22개 판정이 모두 OK다. 즉 각 사례의 `CASE` 줄이 기대값(예: `CASE 2 EQ EQ`, `CASE 5 LT GT`)과 같고, 사례 11은 `PROBE pairs=<0보다 큼> violations=0`이다.

### 원인 후보 (추론, 미검증)

- `Function "qo_plan_cmp" not defined.`와 `Breakpoint 1 (qo_plan_cmp) pending.`은 csql이 `libcubridcs`/`libcubridsa`를 불러오기 전에 gdb가 출력하는 메시지다. 테스트케이스가 `set breakpoint pending on`을 쓰므로 이것만으로는 실패 원인이 아니다.
- `PROBE ERROR`는 `stop()` 안에서만 출력되므로, CI에서도 중단점은 라이브러리 로드 후 해석되어 `qo_plan_cmp`에서 멈춘 것으로 보인다. 따라서 "CI 빌드에 `qo_plan_cmp` 심볼이 없거나 인라인되었다"는 가설은 이 출력과 맞지 않는다.
- `Couldn't write extended state status`는 gdb가 대상 프로세스의 x86 확장 레지스터 상태(XSAVE 영역)를 쓰지 못할 때 내는 오류다. gdb의 inferior 함수 호출은 레지스터를 저장하고 바꾼 뒤 되돌려야 하므로, CI 컨테이너에서 `qo_plan_cmp` 직접 호출이 이 단계에서 실패하는 것으로 보인다. gdb 버전, 커널, CPU 기능(확장 레지스터 크기), 컨테이너의 ptrace 제한이 원인 후보다.
- 그렇다면 결함은 엔진이 아니라 "CI에서 gdb inferior 함수 호출에 의존하는 테스트케이스 설계" 또는 "CI 실행 환경" 쪽이다. 어느 쪽에서 고칠지는 정하지 못했다. 이 이슈는 그 판단이 끝날 때까지 CBRD에 둔다.

### ANALYSIS에서 확인할 것

- 이 테스트케이스가 작성자 환경에서 통과했는지, 그 환경과 CI 환경(gdb 버전, 커널, CPU)의 차이.
- CI 컨테이너에서 임의의 프로그램에 대해 gdb inferior 함수 호출(`print func(...)`)이 되는지. 되지 않으면 CI 환경 문제이고, 되면 csql/CUBRID 라이브러리 쪽 조건을 더 좁힌다.
- 테스트케이스가 inferior 함수 호출 없이 같은 성질(동률 판정의 대칭성)을 검사할 수 있는지. 예를 들면 엔진 unit test로 옮기는 방법이 있다. 후보일 뿐이며 결정은 ANALYSIS에서 한다.
- 수정 전까지 CI에서 이 테스트케이스를 어떻게 다룰지(제외 또는 유지).

### 관련 이슈

- CBRD-27139 (Tested): 이 테스트케이스가 검증하는 원래 수정. 이번 문제는 원래 수정의 결함이 아니라 그 테스트케이스의 CI 실행 문제다.
- CBRD-27146 (Develop): `qo_plan_cmp` 2차 재설계. 같은 함수를 다루므로, 재설계 후에도 이 테스트케이스의 기대값과 호출 방식이 유효한지 함께 확인해야 한다.
