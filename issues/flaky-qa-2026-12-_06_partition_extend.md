# [TC][flaky] _06_partition_extend.sh: vacuum 진행에 따라 달라지는 Avg_rec_len을 고정값 24와 비교해 실패한다

`shell/_32_features_930/issue_12506_show_heap_header/_06_partition_extend/cases/_06_partition_extend.sh`

**한 줄 요약**: `SHOW HEAP CAPACITY`의 `Avg_rec_len`은 vacuum이 레코드에서 insert MVCCID를 지우면 줄어드는 값인데, `_06_partition_extend.sh`가 이를 고정값 24와 비교해 간헐적으로 실패하므로, 비교 방식을 고칠 이슈다.

## Issue Triage

**이슈 수행 목적**: `_06_partition_extend.sh`가 vacuum의 진행 시점과 관계없이 일관된 결과를 내게 한다.

**이슈 수행 이유**: 2026-12-08 ~ 2026-12-22 develop 대상 CI에서 실행 8개가 실패하고 1,359개가 통과했다. PR #9349의 엔진 `4037f93b3f`는 run 50999716326에서 실패하고 run 51010277466에서 통과했다. 실패한 8개 모두 차이가 `Avg_rec_len` 한 줄뿐이다.

**영향**: PR 작성자와 리뷰어가 엔진 변경과 무관한 `test_shell` 실패를 확인하고 재실행해야 한다. 행 수, 페이지 수, 스키마 관련 값은 답지와 같으므로 이 실패는 제품 결함을 가리키지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### 증상

파티션 `p0`를 promote한 뒤 실행하는 마지막 `show heap capacity of dba.x1__p__p0`에서 값이 달라진다.

```text
221c221
<         Avg_rec_len                             : 23
---
>         Avg_rec_len                             : 24
```

| 실행 | 결과 | 답지 |
|---|---|---|
| 48234922340 (PR #8950) | 16 | 24 |
| 48399678173 (PR #8994) | 17 | 24 |
| 48723970059, 49191503692 (PR #8052) | 21 | 24 |
| 49824573137 (PR #8052, 답지를 21로 바꾼 TC 브랜치) | 24 | 21 |
| 50504448575 (develop), 50999716326 (PR #9349), 51005841888 (PR #8688) | 23 | 24 |

PR #8052의 TC 브랜치는 답지를 21로 바꿨다가 이번에는 24가 나와 실패했다. 고정값을 다른 고정값으로 바꾸는 것으로는 해결되지 않는다.

### 원인

- `Avg_rec_len`은 힙 레코드 길이의 합을 레코드 수로 나눈 정수다(`src/storage/heap_file.c`의 `heap_capacity_accum_to_info ()`). 길이에는 MVCC 헤더가 포함된다.
- INSERT로 생긴 레코드에는 8바이트 insert MVCCID가 있다. vacuum은 이 값이 더 필요 없으면 레코드에서 지운다(`src/query/vacuum.c`의 `vacuum_heap_record_insid_and_prev_version ()`).
- 이 테이블의 레코드 100개는 모두 같은 모양이므로, vacuum 전에는 24바이트, 모두 처리된 뒤에는 16바이트가 된다. 일부만 처리되면 평균이 그 사이 값이 된다. 관측된 값 16, 17, 21, 23, 24가 모두 이 범위에 있다.

vacuum의 진행 상태는 로그에 남지 않아 직접 확인하지는 못했다.

### 발생 빈도 (2026-12-08 ~ 2026-12-22, develop 대상 CI)

- 실패 8회 / 통과 1,359회(실패율 약 0.6%)
- 실패한 PR: #8052, #8688, #8950, #8994, #9349. 그 밖에 develop 수동 실행 1회

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/50999716326 (PR #9349, shard 38, 2026-12-22)
- https://github.com/CUBRID/cubrid/actions/runs/51005841888 (PR #8688, shard 19, 2026-12-22)
- https://github.com/CUBRID/cubrid/actions/runs/50504448575 (develop `260f0ef2c6`, shard 04, 2026-12-19)
- 통과(PR #9349, 같은 엔진): https://github.com/CUBRID/cubrid/actions/runs/51010277466

### ANALYSIS 확인 사항

1. `Avg_free_space_per_page`처럼 `Avg_rec_len`도 가리고 비교할지, 16~24 범위로 확인할지 정한다.
2. 같은 디렉터리의 다른 `SHOW HEAP CAPACITY` TC도 `Avg_rec_len`을 고정값과 비교하는지 확인한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- 중복 검색(`CBRD`, `CUBRIDQA`)에서 이 TC의 간헐 실패를 다루는 이슈는 찾지 못했다.
