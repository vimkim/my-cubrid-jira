# [TC][flaky] cbrd_27650.sh: queue 타이머 정지 실패 주입(700002)이 30초 안에 발동하지 않아 S4·S5가 간헐 실패한다

`shell/_06_issues/_26_2h/cbrd_27650/cases/cbrd_27650.sh`

**한 줄 요약**: 연결 워커의 queue 타이머 정지가 실패하는 상황을 검증하는 S4(check 28)와 S5(check 34)가 2026-12-05부터 간헐적으로 실패한다. fault injection 700002가 30초 안에 발동하지 않는 증상이다. 원인은 확인되지 않았으며, 주입 지점에 도달하지 못한 이유를 밝혀 TC가 일관되게 동작하게 하는 이슈다.

## Issue Triage

**이슈 수행 목적**: S4와 S5가 실행할 때마다 queue 타이머 정지 실패 경로에 도달하게 한다. 이를 위해 700002가 발동하지 않은 이유가 TC의 가정에 있는지 엔진에 있는지 가린다.

**이슈 수행 이유**: 2026-12-05부터 2026-12-23까지 서로 다른 PR 8개의 CI 실행 8개에서 이 증상만으로 TC가 실패했다. 같은 기간에 결과가 보관된 이 TC의 실행 1,660개 중 약 0.5%다. 같은 엔진 커밋과 TC 커밋이 다른 실행에서는 통과한 사례가 1건 있다. 이 증상을 추적하는 이슈는 찾지 못했다.

**영향**: PR 작성자와 리뷰어가 `test_shell` 실패가 자기 변경 때문인지 매번 확인해야 한다. 실패한 실행에서는 CBRD-27650 수정 중 queue 타이머 정지 실패를 다루는 부분이 해당 시나리오에서 검증되지 않는다. 제품 결함이라는 증거는 아직 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

[AI 작성] 이 본문은 AI가 CI 실패 로그, TC, 엔진 코드를 읽고 작성했다. 로컬에서 재현하지 않았고, **원인은 확인되지 않았다.** 확인한 사실과 추정을 나누어 적었다.

### TC가 확인하는 내용

S4와 S5는 같은 함수 `kill_dq_in_sleep`으로 실패 상황을 만든다.

1. 세션 `dq`가 `fault_injection_ids=700002`를 설정한다.
2. `dq`가 `select sleep (6) from db_root;`를 실행한다. TC는 `cubrid tranlist`로 이 질의가 실행 중인지 확인한다.
3. `dq`의 csql 프로세스를 kill한다. TC 주석은 이때 연결 닫기가 재시도된다고 설명한다.
4. 서버 오류 로그에 `fault injection: fail`이 나오기를 30초 동안 기다린다. 나오지 않으면 NOK를 쓰고 그 시나리오의 나머지 확인을 건너뛴다.

S4는 `dq`의 워커에 다른 세션이 있는 경우를, S5는 없는 경우를 본다.

### 증상

```text
cbrd_27650-28 : NOK S4: fault injection 700002 did not fire within 30 s
```

S5에서 실패하면 다음과 같다.

```text
cbrd_27650-34 : NOK S5: fault injection 700002 did not fire within 30 s
```

### 실패한 실행

모두 64bit optdebug 빌드이고, 각 실행에서 NOK는 표의 한 건뿐이다.

| 완료 시각(UTC) | PR | 엔진 커밋 | 실패한 확인 | CI 실행 |
|---|---|---|---|---|
| 2026-12-05 09:28 | #8826 | `03bb2bc8f6` | S5 (34) | [47500665472](https://github.com/CUBRID/cubrid/actions/runs/47500665472) |
| 2026-12-12 05:45 | #9077 | `35b3124f73` | S4 (28) | [48934057195](https://github.com/CUBRID/cubrid/actions/runs/48934057195) |
| 2026-12-14 01:57 | #9112 | `872e9dc7bf` | S5 (34) | [49189045078](https://github.com/CUBRID/cubrid/actions/runs/49189045078) |
| 2026-12-15 08:58 | #9193 | `37588e6ee7` | S5 (34) | [49478236453](https://github.com/CUBRID/cubrid/actions/runs/49478236453) |
| 2026-12-22 09:18 | #9357 | `e1c96b401d` | S4 (28) | [51011927486](https://github.com/CUBRID/cubrid/actions/runs/51011927486) |
| 2026-12-23 09:54 | #9449 | `d94a75bd39` | S5 (34) | [51285035000](https://github.com/CUBRID/cubrid/actions/runs/51285035000) |
| 2026-12-23 11:04 | #9305 | `a19ee6d55b` | S5 (34) | [51297601259](https://github.com/CUBRID/cubrid/actions/runs/51297601259) |
| 2026-12-23 12:09 | #9457 | `24889d112d` | S4 (28) | [51306852751](https://github.com/CUBRID/cubrid/actions/runs/51306852751) |

엔진 커밋은 PR을 develop에 병합해 만든 CI용 커밋이다.

### 확인한 사실

**CI 로그**

- 엔진 `35b3124f73`과 TC 저장소 커밋 `3ad796a6e6`의 조합은 48934057195에서 실패하고 [48939489889](https://github.com/CUBRID/cubrid/actions/runs/48939489889)에서 통과했다.
- 실패한 8개 실행 모두 `sleep (6)`이 실행 중임을 확인한 뒤 `dq`를 kill했다. 확인을 시작한 때부터 kill 직후까지 TC의 초 단위 시계로 0~1초였다. 따라서 sleep이 6초를 채우고 끝난 뒤에 kill한 것은 아니다.
- 51306852751에서는 S4만 실패했고, 같은 700002를 쓰는 S5는 통과했다. 서버 로그에 fault injection 외의 assertion 줄은 없었다.
- TC 파일은 2026-11-26(cubrid-testcases-private-ex #5182) 이후 바뀌지 않았다.

**코드** (develop `9c63c1786c`를 읽은 내용이며 실행해서 확인하지 않았다)

- 700002는 queue 타이머가 등록된 상태에서 그 타이머를 해제할 때만 검사된다([connection_worker.cpp:1507](https://github.com/CUBRID/cubrid/blob/9c63c1786c5d0f3a98191eaa5bf4c2f4b5d7c528/src/connection/connection_worker.cpp#L1491-L1510)).
- queue 타이머는 연결 닫기를 재시도할 때만 등록된다([connection_worker.cpp:1069](https://github.com/CUBRID/cubrid/blob/9c63c1786c5d0f3a98191eaa5bf4c2f4b5d7c528/src/connection/connection_worker.cpp#L1050-L1074)). 닫기가 한 번에 끝나면 700002는 발동할 수 없다.
- 닫기는 먼저 그 연결의 작업 스레드를 중단시켜 깨우고, 이어서 아직 실행 중인 작업 스레드가 있는지 센다. 남아 있으면 재시도한다([connection_worker.cpp:1162](https://github.com/CUBRID/cubrid/blob/9c63c1786c5d0f3a98191eaa5bf4c2f4b5d7c528/src/connection/connection_worker.cpp#L1158-L1180)).
- `SLEEP()`은 이 중단을 받으면 남은 시간을 기다리지 않고 바로 깨어난다([arithmetic.c:5278](https://github.com/CUBRID/cubrid/blob/9c63c1786c5d0f3a98191eaa5bf4c2f4b5d7c528/src/query/arithmetic.c#L5276-L5310)). 이 동작은 CBRD-26904(#7272, 2026-06-24)에서 들어왔고, TC는 그 뒤인 2026-11-17에 추가됐다.
- 700002의 1회 발동 상태는 `fault_injection_ids`에 700002가 있을 때만 바뀐다. 설정하기 전에 상태가 미리 소모되지는 않는다.

### 추정 (확인되지 않음)

가장 유력한 가설은 `dq`의 닫기가 재시도 없이 한 번에 끝났다는 것이다. 깨어난 `sleep` 질의가 워커가 작업 스레드를 세기 전에 끝나면 남은 작업이 없으므로, 재시도도 queue 타이머도 생기지 않고 700002도 발동하지 않는다. 두 스레드의 실행 순서에 달린 일이므로 드물게 실패하는 양상과 맞는다.

이 가설이 맞으면 "sleep 중에 kill하면 닫기가 재시도된다"는 TC의 가정이 원인이고 엔진 결함은 아니다. 다만 실패한 실행에서 닫기가 실제로 재시도됐는지는 보관된 로그로 알 수 없다. 재시도했는데 타이머 해제에 이르지 못한 엔진 문제도 배제하지 못했다.

첫 실패가 2026-12-05인 이유도 모른다. 2026-11-26 10:00(UTC)부터 그날 전까지 결과가 보관된 실행 737개에는 이 증상이 없었지만, 발생률이 낮아 우연인지 다른 변경의 영향인지 구별하지 못했다.

### ANALYSIS에서 확인할 것

- 실패할 때 `dq`의 닫기가 재시도됐는지 로그로 남겨 위 가설을 확인한다.
- 가설이 맞으면 `sleep`에 기대지 않고 닫기 재시도를 확실히 만드는 방법을 정한다. S4와 S5를 함께 고친다.
- 재시도가 있었는데도 발동하지 않았다면 엔진의 queue 타이머 해제 경로를 조사한다.

### 관련 이슈

- [CUBRIDQA-1757](https://jira.cubrid.org/browse/CUBRIDQA-1757): 같은 TC의 S1에서 700001이 발동하지 않는 실패다. 세션 재배치 시점에 관한 문제여서 이 이슈와 다르다.
- [CBRD-28288](https://jira.cubrid.org/browse/CBRD-28288): 서버 시작 직후의 연결 배치 결함이며 해결됐다. 이 수정에 맞춰 S5의 배치 조건을 바꾼 TC에서도 이 실패가 난다.
- [CBRD-27650](https://jira.cubrid.org/browse/CBRD-27650): 이 TC가 검증하는 엔진 수정이다.
- [CBRD-28582](https://jira.cubrid.org/browse/CBRD-28582): 2026년 12월 develop CI의 flaky TC를 모아 추적하는 이슈다.

이 TC의 다른 실패는 이 이슈에서 다루지 않는다. 47744038774(PR #8992)에서는 S1부터 S5까지 주입이 모두 발동하지 않았고, PR #7837의 실행 4개는 S0에서 세션 연결에 실패했다.
