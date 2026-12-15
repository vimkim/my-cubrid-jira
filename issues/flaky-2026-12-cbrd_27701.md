# [TC][flaky] cbrd_27701.sql: 외부 테이블 tb의 i_tb_cd 인덱스 스캔이 간헐적으로 bitmap heap scan으로 계획되어 질의 계획이 정답과 달라진다

`sql/_36_guava/cbrd_27701/cases/cbrd_27701.sql`

**한 줄 요약**: 2026-12-14부터 develop CI에서 `cbrd_27701.sql`이 간헐 실패하는데, 세 실패 모두 조인 순서와 결과는 같고 Case 1~6의 외부 스캔 `i_tb_cd`에 `(bitmap heap scan)` 표시만 붙었으므로, 계획 선택이 흔들리는 원인을 찾아 TC 또는 비용 판단을 안정화할 이슈다.

## Issue Triage

**이슈 수행 목적**: `cbrd_27701.sql`이 같은 엔진·같은 TC 커밋에서 매번 같은 질의 계획을 출력하게 하고, 외부 스캔의 bitmap heap scan 선택이 실행마다 달라지는 원인이 통계 샘플링에 따른 TC 경계 문제인지 비용 계산 결함인지 판정한다.

**이슈 수행 이유**: 최근 14일 develop 대상 CI에서 실패 3회 / 통과 1,448회(PR 2개와 develop 푸시 실행 1건)다. 같은 엔진 `17a6a8e7c0`(PR #9165)에서 통과 2회와 실패 1회가 함께 나왔다. 2026-12-01~12-13에는 실패 0회 / 통과 1,203회였고, 실패는 2026-12-14 이후에만 3회(통과 271회) 나왔다. develop 커밋 `8b09d719a7`을 빌드한 develop 푸시 실행에서도 실패했으므로 PR 변경과 무관하다.

**영향**: `test_sql` shard에서 이 TC가 엔진 변경과 무관하게 실패해 PR 작성자와 리뷰어가 재실행과 원인 확인을 반복한다. 결과 행 수(200)와 조인 순서는 바뀌지 않아 질의 결과 오류는 관찰되지 않았다. 다만 같은 통계 조건에서 계획이 실행마다 달라지는 원인이 비용 계산에 있다면 다른 질의의 계획 안정성에도 영향이 있을 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### TC가 확인하는 내용

CBRD-27701 수정(샘플링 `UPDATE STATISTICS`에서 다중 컬럼 인덱스 prefix의 distinct 수 추정에 키 값 전체를 해시) 검증 TC다. 80만 행 `ta`와 `tb`를 만들고 기본(샘플링) `update statistics on ta, tb;`를 실행한 뒤, Case 1~6에서 `tb`를 외부(`i_tb_cd` 인덱스 스캔), `ta`를 내부로 하는 idx-join이 선택되는지 `--@queryplan`으로 확인한다.

### 증상

세 실패 실행 모두 차이는 같은 6줄뿐이다. Case 1~6의 외부 스캔 `i_tb_cd`에 `(bitmap heap scan)`이 붙는다. 조인 방식(idx-join), 외부/내부 테이블, 내부 인덱스, `count(*)` 결과 200은 정답과 같다.

```text
59c59
<                index: i_tb_cd term[?]
---
>                index: i_tb_cd term[?] (bitmap heap scan)
(81, 103, 125, 147, 169번째 줄도 같다)
```

실패한 실행의 Case 1 계획(run 49576401410):

```text
idx-join (inner join)
    outer: iscan
               class: tb node[?]
               index: i_tb_cd term[?] (bitmap heap scan)
               cost:  ? card ?
    inner: iscan
               class: ta node[?]
               index: i_ta_ka term[?]
               sargs: term[?]
```

세 실행 모두 shard 09에서 이 TC만 실패했고 core는 없었다. 같은 shard의 앞선 TC가 서버를 중단시켜 생긴 연쇄 실패가 아니다.

### 발생 빈도 (2026-12-02 ~ 2026-12-16, develop 대상 CI)

- 실패 3회 / 통과 1,448회(실패율 0.2%), PR 2개와 develop 푸시 실행 1건
- 같은 엔진·같은 TC 커밋에서 통과와 실패가 함께 나온 묶음 1건: 엔진 `17a6a8e7c0`(PR #9165)에서 run 49517880336 PASS, run 49583777958 FAIL, run 49636172178 PASS
- 2026-12-01~12-13 실행 1,203회는 모두 통과했다. 실패한 세 엔진(`fb52253e76`, `8b09d719a7`, `17a6a8e7c0`)은 모두 2026-12-13 develop에 들어간 CBRD-28060(`b4f3293605`, 해시 값을 비교와 일치시키는 변경으로 B-tree 통계도 이 해시를 쓴다)을 포함한다. 시기는 일치하지만 인과관계는 확인하지 않았다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/49576401410 (develop 푸시, 엔진 `8b09d719a7`, shard 09, 2026-12-15)
- https://github.com/CUBRID/cubrid/actions/runs/49583777958 (PR #9165, 엔진 `17a6a8e7c0`, shard 09, 2026-12-15)
- https://github.com/CUBRID/cubrid/actions/runs/49190443020 (PR #9002, 엔진 `fb52253e76`, shard 09, 2026-12-14)

### ANALYSIS 확인 사항

1. `tb.cd = 5`(200행) 외부 인덱스 스캔에서 bitmap heap scan의 이득(`qo_bitmap_heap_gain ()`, `src/optimizer/query_planner.c`)이 0 근처라서, 샘플링 통계의 작은 차이로 선택이 바뀌는지 확인한다. 같은 데이터에서 `update statistics`를 여러 번 실행해 `tb`의 행 수·페이지 수·`i_tb_cd` 통계 값이 실행마다 달라지는지 본다.
2. 2026-12-13 CBRD-28060(`b4f3293605`) 전후로 같은 TC의 통계 값과 bitmap heap scan 이득이 달라졌는지 확인한다.
3. 이 TC가 검증하려는 것은 조인 순서와 내부 테이블 선택이므로, 원인이 TC 경계라면 외부 스캔의 bitmap heap scan 여부가 결과에 영향을 주지 않도록 TC를 고칠지(예: `tb` 통계를 고정하거나 계획 비교 범위 조정), 원인이 비용 계산이라면 엔진을 고칠지 정한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CBRD-27701: 이 TC의 원래 수정 이슈
- CBRD-28032: bitmap heap scan 도입
- CBRD-28060: 2026-12-13 해시 함수 변경(B-tree 통계 포함), 실패 시작 시기와 겹친다
