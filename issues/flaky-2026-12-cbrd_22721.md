# [TC][flaky] cbrd_22721.sql: BENCHMARK 실행 시간 비교가 드물게 NOK가 되어 정답과 달라진다

`sql/_13_issues/_19_1h/cases/cbrd_22721.sql`

**한 줄 요약**: develop CI에서 BENCHMARK 함수 TC인 cbrd_22721이 드물게 실패한다. TC가 BENCHMARK가 돌려준 실행 시간을 0이나 다른 BENCHMARK 결과와 비교하므로, 시간 측정 해상도나 러너 부하 때문에 비교 결과가 뒤집히는 TC 결함인지 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: cbrd_22721이 같은 엔진, 같은 TC에서 일관되게 통과하게 하고, 실패가 실행 시간 비교 때문인지 BENCHMARK 함수 결함 때문인지 가린다.

**이슈 수행 이유**: 최근 14일(2026-11-27 ~ 2026-12-10) 동안 PR 2개에서 2회 실패했다(통과 2,035회, 실패율 0.1%). 같은 엔진·TC 커밋에서 실패와 통과가 함께 나온 묶음이 1건이다. 보관된 2026-10-14 이후 기록(2,459건)에서는 PR 3개에서 4회 실패했다. 실패한 두 실행 중 하나(run 47122424038)에서는 그 shard에서 실패한 TC가 이 TC 하나뿐이었다.

**영향**: 무관한 PR의 CI가 이 TC 하나로 실패해 재실행이나 조사가 필요하다. 엔진 결함 가능성은 낮지만, 실패 diff가 남지 않아 지금은 BENCHMARK 함수가 0이나 잘못된 값을 돌려준 경우를 배제할 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

CBRD-22721에서 추가된 BENCHMARK 함수 TC다. BENCHMARK의 반환값(실행 시간)을 다음과 같이 비교한다.

```text
select if(benchmark(10,sum(a))>0, 'OK', 'NOK') from t;
select if(benchmark(10,avg(a))>0, 'OK', 'NOK') from t;
select if(benchmark(10,now())>0, 'OK', 'NOK');
select if(benchmark(100,now())> benchmark(10,now()), 'OK', 'NOK');
select if(benchmark(10,json_object(b,c))>0, 'OK', 'NOK') from t;
```

- `benchmark(10, ...) > 0`은 10회 실행 시간이 측정 해상도보다 짧으면 0이 되어 NOK가 될 수 있다.
- `benchmark(100, now()) > benchmark(10, now())`는 두 실행 시간이 같거나, 러너 부하로 10회 쪽이 더 오래 걸리면 NOK가 된다.

### 증상

CI에는 실패한 실행의 결과 diff가 남지 않았다. 남은 기록은 TC 판정(nok)과 실행 시간뿐이다.

| run | PR | shard | 엔진 | TC 소요 시간 |
|---|---|---|---|---|
| 44460264113 (2026-11-19) | 7374 | 03 | `8a1f93c5e9` | 16ms |
| 47122424038 (2026-12-03) | 8887 | 03 | `f5847b791c` | 23ms |
| 48542044744 (2026-12-10) | 9000 | 00 | `223b180595` | 24ms |

- 통과 실행의 소요 시간 중앙값은 22ms(범위 14~64ms)다. 실패 실행도 같은 범위라 서버 비정상 종료 뒤의 연쇄 실패로 보이지 않는다.
- run 47122424038에서는 shard 03의 실패 TC가 이 TC 하나뿐이다. run 48542044744에서는 같은 shard에서 다른 디렉터리의 TC 9개도 실패했지만, 이 TC는 정상 소요 시간 안에 실행됐다.

### 발생 빈도 (2026-11-27 ~ 2026-12-10, develop 대상 CI)

- 14일 기준 실패 2회 / 통과 2,035회 (실패율 0.1%), PR 2개, 같은 엔진·TC 커밋 혼재 묶음 1건
- 보관된 2026-10-14 이후 기록 2,459건 중 실패 4건, PR 3개(PR 7374에서 같은 엔진·TC 커밋으로 2회)

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/48542044744 (PR #9000, shard 00, 2026-12-10)
- https://github.com/CUBRID/cubrid/actions/runs/47122424038 (PR #8887, shard 03, 2026-12-03)
- https://github.com/CUBRID/cubrid/actions/runs/44460264113 (PR #7374, shard 03, 2026-11-19)

### ANALYSIS 확인 사항

- 실패한 줄이 어느 비교인가? CI에 diff가 남지 않았으므로, 로컬에서 이 TC를 반복 실행하거나 BENCHMARK 반환값을 직접 출력해 0이 나오는 빈도와 `benchmark(100, now())`와 `benchmark(10, now())`가 같거나 뒤집히는 빈도를 확인한다.
- BENCHMARK가 쓰는 시간 측정 해상도는 얼마인가? 해상도가 실행 시간보다 거칠면 `> 0` 비교 자체가 불안정하다.
- TC 쪽 해결 후보: 실행 시간 비교를 `>= 0`이나 NULL 아님 확인으로 바꾸거나, 반복 횟수를 늘려 측정값이 해상도보다 충분히 크게 한다. 두 BENCHMARK의 크기 비교는 부하에 따라 뒤집힐 수 있으므로 제거를 검토한다.
- BENCHMARK가 0이나 음수를 돌려준 것이 확인되면 엔진 결함으로 나누고 QA Scenario를 Required로 바꾼다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CBRD-22721: 이 TC를 추가한 BENCHMARK 함수 이슈 (Closed)
- CBRD-22729: Agg+benchmark time difference (Closed)
- 중복 검색 결과: cbrd_22721 간헐 실패를 다루는 열린 이슈 없음
