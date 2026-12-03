# [TC][flaky] 01_fetch_gate_probes.sql: 재실행 CI에서 앞선 TC들이 남긴 세션 변수가 20개 한도를 채워 set @p가 -1071로 실패한다

`sql/_36_guava/cbrd_27510/cases/01_fetch_gate_probes.sql`

**한 줄 요약**: 2026-12-02 cubrid-testcases에 `cbrd_28426.sql`이 추가된 뒤, 실패 케이스 재실행 CI 실행 중 `sql/_13_issues`를 포함하는 실행에서 `01_fetch_gate_probes.sql`이 매번 실패한다. 앞서 실행된 TC들이 지우지 않은 세션 변수가 한 세션의 한도(20개)를 채워 이 TC의 `set @p = 0.5`가 거부된다. 이 이슈는 TC가 실행 순서와 무관하게 같은 결과를 내게 한다.

## Issue Triage

**이슈 수행 목적**: `01_fetch_gate_probes.sql`이 같은 세션에서 먼저 실행된 다른 TC가 남긴 세션 변수 개수와 무관하게 같은 결과를 내게 한다. 같은 원인으로 다른 TC가 깨지지 않도록 세션 변수를 남기는 TC도 함께 정리한다.

**이슈 수행 이유**: 최근 14일 동안 이 TC는 3번 실패하고 1503번 통과했다. 실패 3번은 모두 2026-12-02 19:08Z 이후에 PR 3개(#8883, #8878, #8863)의 재실행 CI 실행에서 나왔고, 실패 내용(diff)이 모두 같다. 같은 엔진 커밋과 같은 TC 커밋으로 실행했을 때 한 실행은 실패하고 다른 실행은 통과한 사례도 있다(엔진 `1883660171`, TC `c354e536dd`). 결과를 가른 것은 엔진이 아니라 같은 세션에서 먼저 실행된 TC 목록이다.

**영향**: 재실행 CI에 `sql/_13_issues`가 포함되면 이 TC는 매번 실패한다. 그래서 다른 TC 실패를 확인하려고 재실행한 PR 작성자가 무관한 실패를 다시 조사해야 한다. 엔진 결함은 아니다. 다만 세션 변수를 남기는 TC가 하나 더 추가되면, 같은 방식으로 실패하는 TC가 늘어나거나 일반 CI 실행에서도 실패가 나타날 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 증상

TC의 Case 7에서 세션 변수 `@p`를 만드는 문장이 `-1071`(`ER_SES_TOO_MANY_VARIABLES`)로 실패한다. 그다음 문장은 `@p`가 없으므로 `-1070`(`ER_SES_VARIABLE_NOT_FOUND`)으로 실패한다. 실패 3번의 diff가 같다.

```text
[Query]
set @p = 0.5;
--- answer
+++ actual
-0
+Error:-1071

[Query]
select percentile_cont(@p) within group (order by i), percentile_disc(@p) within group (order by c) from fg_t;
--- answer
+++ actual
-percentile_cont( cast(@p as double)) within group (order by i)    percentile_disc( cast(@p as double)) within group (order by c)
-102.0     1.5
+Error:-1070
```

엔진은 세션 하나에 세션 변수를 20개까지만 허용한다(`src/session/session.c`의 `MAX_SESSION_VARIABLES_COUNT 20`). 이 TC는 `@p` 전에 자기 변수 8개(`@v`, `@w`, `@a`, `@b`, `@n`, `@tmp`, `@u`, `@z`)를 만들고 마지막에 모두 지운다. 따라서 `@p`가 거부되려면 TC가 시작할 때 이미 다른 이름의 세션 변수가 12개 이상 있어야 한다. 즉 앞서 실행된 TC들이 남긴 세션 변수가 같은 세션에 쌓여 있었다.

### 실패 조건

- 실패는 모두 재실행 CI 실행(CI 산출물 `split.meta` 기록상 `unit=case`, `par=1`)에서 나왔다. 이 실행은 shard 00 하나에서 약 2,400개 케이스를 병렬도 1로 차례로 실행한다. 일반 CI 실행에서는 이 TC가 다른 shard(09)에서 병렬도 10으로 디렉터리 단위로 나뉘어 실행되며, 이 기간에 한 번도 실패하지 않았다.
- 2026-11-30 이후 재실행 CI 실행 19건 중 실패는 3건이다. 실패 3건은 모두 `sql/_13_issues` 케이스 약 2,000개를 포함한다. `sql/_13_issues`를 포함하지 않은 재실행은 실패한 실행과 같은 엔진이어도 모두 통과했다.
- 2026-11-30에 `sql/_13_issues`를 포함해 실행된 큰 재실행 2건(2,317개, 2,290개 케이스)은 통과했다. 그 뒤 달라진 점은 2026-12-02 13:12 KST에 cubrid-testcases develop에 들어간 `sql/_13_issues/_26_2h/cases/cbrd_28426.sql`(CBRD-28426, cubrid-testcases PR #4504)이다. 이 TC는 세션 변수 5개(`@v_ord`, `@v_a`, `@v_b`, `@v_e`, `@v_c`)를 만들고 지우지 않는다.

### 세션 변수 개수 대조 (추론 포함)

실행 경로 순서로 이 TC보다 먼저 실행되는 TC가 남기는 세션 변수 이름을 TC 소스에서 셌다. CI가 케이스를 경로 오름차순으로 한 세션에서 실행한다는 것은 추론이다. 그러나 개수가 한도와 정확히 맞는다.

| 재실행 | 앞선 TC가 남긴 변수 | TC가 새로 만드는 변수 | `set @p` 직전 개수 | 결과 |
|---|---|---|---|---|
| 2026-12-02 이후 큰 재실행 | 14개 | 6개(`@v`, `@w`는 이미 남은 이름과 같다) | 20 | `-1071` 실패 |
| 2026-11-30 큰 재실행 | 9개 | 6개 | 15 | 통과 |

남은 변수 14개는 TC 9개에서 나온다. `cbrd_28426.sql`이 5개(`@v_ord`, `@v_a`, `@v_b`, `@v_e`, `@v_c`)를 남긴다. `cbrd_26486` 디렉터리의 `01_uuid_basic.sql`, `07_uuid_merge_trigger.sql`, `12_uuid_replace.sql`, `13_uuid_truncate.sql`이 모두 7개를 남긴다. `cbrd_25567.sql`, `cbrd_26104.sql`, `cbrd_26707.sql`은 `@v`를, `cbrd_27329.sql`은 `@w`를 남긴다.

### 발생 빈도 (2026-11-19 ~ 2026-12-03, develop 대상 CI)

- 실패 3회, 통과 1503회. 모두 2026-12-02 19:08Z 이후의 실패이고 PR 3개에서 나왔다.
- `cbrd_28426.sql`이 들어간 뒤 `sql/_13_issues`를 포함한 재실행 3건이 모두 실패했다. 같은 기간 일반 CI 실행(shard 09)에서는 모두 통과했다.
- 같은 엔진·TC 커밋에서 통과와 실패가 섞인 사례: 엔진 `1883660171`, TC `c354e536dd`에서 2,394개 케이스 재실행은 실패했고 385개 케이스 재실행은 통과했다. 엔진 `3e316879c8`(PR #8878)도 재실행은 실패했고 그 뒤 일반 CI 실행은 통과했다.
- 2026-11-19의 실패 1회(PR #7374, `feature/CBRD-26246-develop`)는 `-1396`, `-493` 등 다른 diff이므로 이 이슈와 무관하다.

### 실패 예시

- <https://github.com/CUBRID/cubrid/actions/runs/47024464840> (PR #8878, sql shard 00, 2026-12-03)
- <https://github.com/CUBRID/cubrid/actions/runs/47003959098> (PR #8863, sql shard 00, 2026-12-03, 이 TC만 실패)
- <https://github.com/CUBRID/cubrid/actions/runs/46941393818> (PR #8883, sql shard 00, 2026-12-02, 이 TC만 실패)

47024464840에서 함께 실패한 `cbrd_28126.sql`, `cbrd_28247.sql`, `cbrd_24111.sql`은 실행 계획이나 trace 출력 diff였다. 세션 변수와 무관하며, 재실행의 원래 대상이었던 실패로 보인다.

### ANALYSIS 확인 사항

- CI 재실행이 실제로 케이스를 경로 순서로 한 세션(한 연결)에서 실행하는지, 그리고 일반 실행과 연결 재사용 방식이 다른지.
- 어디를 고칠지: 세션 변수를 남기는 TC(`cbrd_28426.sql`과 위 TC들)에 `deallocate variable`을 추가할지, `01_fetch_gate_probes.sql`이 다른 TC의 세션 변수에 영향받지 않게 할지, CI 실행기가 TC 파일 사이에 세션을 초기화하게 할지. 후보일 뿐이며 결정은 ANALYSIS에서 한다.
- 다른 TC 중 같은 원인으로 재실행에서만 실패할 수 있는 TC(세션 변수를 많이 만드는 TC)가 있는지.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC(상위 이슈).
- CBRD-27510: 이 TC가 검증하는 원래 기능.
- CBRD-28426: 세션 변수 5개를 남기는 `cbrd_28426.sql`을 추가한 이슈(Resolved).
