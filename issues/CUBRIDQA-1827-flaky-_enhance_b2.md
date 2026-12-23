# [TC][flaky] _enhance_b2.sh: 두 DROP TABLE의 실행 시간 순서가 뒤바뀌면 결과 순서가 답지와 달라져 실패한다

`shell/_01_utility/_40_broker/_enhance_b2/cases/_enhance_b2.sh`

**한 줄 요약**: `_enhance_b2.sh`가 실행 시간 순으로 정렬되는 `broker_log_top -t`의 출력에서 같은 문장 `DROP TABLE IF EXISTS a` 두 개를 나온 순서대로 비교해, 두 문장의 실행 시간이 뒤바뀌면 실패하므로, 순서와 관계없이 판정하도록 고칠 이슈다.

## Issue Triage

**이슈 수행 목적**: `_enhance_b2.sh`가 두 `DROP TABLE`의 실행 시간과 관계없이 같은 엔진·같은 TC에서 일관된 결과를 내게 한다.

**이슈 수행 이유**: 2026-12-10 ~ 2026-12-23 develop 대상 CI에서 10번 실패하고 1,357번 통과했다. 실패는 서로 다른 PR 10개에서 났고 차이가 모두 같다. 2026-12-23 하루에만 5번 실패했다. PR #9490에서는 같은 엔진 빌드가 한 번 통과하고 한 번 실패했다.

**영향**: PR 작성자와 리뷰어가 자기 변경과 무관한 `test_shell` 실패를 확인하고 재실행해야 한다. 출력된 문장과 번호는 모두 맞고 두 블록의 순서만 다르므로, 이 실패는 제품 결함을 가리키지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### 증상

`DROP TABLE IF EXISTS a`의 두 블록(`P 1 0`과 `P 7 0`)이 답지와 반대 순서로 나온다. 나머지 블록은 모두 같다.

```text
Q DROP TABLE IF EXISTS a?          Q DROP TABLE IF EXISTS a?
P 1 0                         <
E 1 0                         <
C 1                           <
T                             <
Q DROP TABLE IF EXISTS a?     <
P 7 0                              P 7 0
E 7 0                              E 7 0
C 7                                C 7
                              >    T
                              >    Q DROP TABLE IF EXISTS a?
                              >    P 1 0
                              >    E 1 0
                              >    C 1
```

### 원인

- `Enhance_b2.java`는 `DROP TABLE IF EXISTS a`를 처음(1번 문장, 테이블이 없음)과 마지막(7번 문장, 테이블을 실제로 지움)에 한 번씩 실행한다.
- `broker_log_top -t`는 트랜잭션을 실행 시간이 긴 것부터 `log_top.t`에 쓴다(`src/broker/broker_log_top_tran.c`의 `info_add ()`, `print_result ()`).
- TC는 변환한 `out.log`에서 `DROP TABLE IF EXISTS a`가 나온 첫째 줄과 둘째 줄을 차례로 잘라 `out.answer`와 비교한다. 답지는 7번 문장이 1번 문장보다 오래 걸린 경우의 순서다. 1번 문장이 더 오래 걸리면 순서가 바뀌어 실패한다.
- 2026-12-08 이전에는 모든 문장의 번호가 `1`이어서 두 블록의 내용이 같았고, 순서가 바뀌어도 드러나지 않았다. CBRD-27951의 TC 변경(cubrid-testcases-private-ex `f3e58c865`)으로 문장마다 번호가 달라지면서 실패로 나타났다.

각 문장의 실제 실행 시간은 CI 로그에 남지 않는다. 위 설명은 엔진 코드, TC, 실패 출력의 모양에서 판단한 것이다.

### 발생 빈도 (2026-12-10 ~ 2026-12-23, develop 대상 CI)

- 실패 10회 / 통과 1,357회(실패율 약 0.7%)
- 실패한 PR: #7343, #7837, #8850, #9061, #9184, #9279, #9451, #9472, #9486, #9490
- 2026-12-08에도 같은 모양의 실패가 1회 있었다(PR #9049). 2026-12-08 ~ 12-09의 다른 실패는 CBRD-27951의 엔진과 TC 중 한쪽만 반영된 실행에서 번호가 달라진 것이라 이 이슈와 다르다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/51420327120 (PR #9490, shard 08, 2026-12-23. 같은 엔진의 run 51408394577은 통과)
- https://github.com/CUBRID/cubrid/actions/runs/51392367253 (PR #9486, shard 29, 2026-12-23)
- https://github.com/CUBRID/cubrid/actions/runs/51297579745 (PR #9451, shard 22, 2026-12-23)

### ANALYSIS 확인 사항

1. 두 블록을 번호로 구분해 찾거나 정렬한 뒤 비교하면, 이 TC가 확인하려는 `broker_log_converter` 동작을 그대로 검증할 수 있는지 확인한다.
2. `out_win.answer`도 같은 순서를 가정하므로 함께 고칠지 정한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- CBRD-27951: 문장 번호가 바뀌어 답지를 고친 이슈 (`Relates` 연결)
- 중복 검색(`CBRD`, `CUBRIDQA`)에서 이 TC의 간헐 실패를 다루는 이슈는 찾지 못했다.
