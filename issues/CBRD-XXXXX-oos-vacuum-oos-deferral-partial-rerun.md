# [OOS] OOS 파일 조회 실패로 interrupted된 vacuum 블록은 실패한 heap만 다시 처리하게 한다

**한 줄 요약**: CBRD-28276 분석에서 OOS 파일 조회 하나가 실패해도 vacuum이 같은 로그 블록의 일반 테이블 작업까지 통째로 다시 실행한다는 것을 재현했다. 이 이슈는 그 재실행을 실패한 heap으로 좁히는 후속 작업이다.

## Issue Triage

**이슈 수행 목적**: 한 heap의 OOS 파일 조회가 실패해 vacuum 블록을 다시 처리할 때, 이미 끝난 B-tree와 다른 heap의 vacuum은 반복하지 않는다.

**이슈 수행 이유**: OOS VFID 조회가 실패하면 vacuum은 그 블록 전체를 interrupted로 표시한다. 재시도 커서는 블록 단위로만 일을 기억하므로, 다음 재실행에서 로그를 처음부터 다시 읽고 같은 블록의 모든 B-tree와 heap vacuum을 다시 한다. 실패와 관계없는 일반 테이블 작업이 실패 횟수만큼 반복된다. CBRD-28276의 첫 수정([CUBRID/cubrid#9124](https://github.com/CUBRID/cubrid/pull/9124))은 재실행 빈도만 줄이고, 재실행 한 번의 범위는 바꾸지 않는다.

**영향**: OOS 테이블과 일반 테이블의 변경이 같은 로그 블록에 섞인 DB에서, OOS 조회 실패가 이어지는 동안 일반 테이블의 vacuum 비용(CPU, page fix, 오류 로그)이 재실행마다 반복된다. 결과는 같으므로(재실행은 멱등이다) 정확성 문제는 아니다. 조회 실패가 얼마나 자주, 얼마나 오래 일어나는지는 알 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 현재 동작

코드 위치는 develop `7cba3fe9e4` 기준이다.

- `vacuum_heap_prepare_oos_vfid` 가 heap header에서 OOS VFID를 읽지 못하면 `ER_VACUUM_OOS_LOOKUP_DEFERRED` 를 돌려준다(`src/query/vacuum.c:2363-2405`).
- `vacuum_heap` 은 그 heap의 남은 페이지만 건너뛰고 다른 heap은 계속 처리한다(`vacuum.c:1610-1630`). 블록 끝에서 이 deferral이 블록을 interrupted로 만든다(`vacuum.c:3930-3966`). `RVOOS_NOTIFY_VACUUM` 처리의 조회 실패도 같은 방식으로 블록을 interrupted로 만든다(`vacuum.c:3887-3915`).
- 재시도 커서(`vacuum_job_cursor`)는 interrupted 블록 ID만 기억한다. 재실행은 그 블록의 모든 로그 레코드를 `was_interrupted = true` 로 다시 처리한다.

### 재현 결과 (CBRD-28276 1단계, debug 빌드)

한 로그 블록에 일반 테이블 `ta`(PK, 300행) DELETE, OOS 테이블 `tb`(3행) DELETE, filler 변경이 함께 들어가게 했다. 그다음 gdb로 vacuum의 `tb` OOS VFID 조회가 계속 실패하게 했다.

| 조건 | 75초 동안 재실행 | 재실행 한 번마다 다시 한 일 |
|---|---|---|
| 수정 전 (1초 주기 재시도) | 21회 | `ta` PK의 `btree_vacuum_object` 300건, `ta` heap 5페이지, filler heap 18페이지 |
| CUBRID/cubrid#9124 적용 (지수 back-off) | 6회 | 같음 |

주입을 멈추면 다음 재실행에서 블록이 끝나고 OOS chain도 회수되었다.

### 범위

- 포함: OOS 조회 실패(heap deferral과 `RVOOS_NOTIFY_VACUUM` deferral)로 interrupted된 블록의 재실행 범위.
- 제외: 재실행 간격과 로그 억제(CBRD-28276, CUBRID/cubrid#9124), 커밋된 OOS 회수의 fail-stop 정책(OOS-ADR-0008, CBRD-28276 항목 3).

### ANALYSIS 확인 사항

- CUBRID/cubrid#9124 병합 뒤에도 이 비용이 문제가 되는지 먼저 측정한다. 예: 영구 OOS 조회 실패 1건이 섞인 블록이 10분 동안 만드는 추가 B-tree vacuum 호출 수.
- 실패한 heap만 다시 처리하려면 블록별 "다시 처리할 heap VFID 집합"을 어디에 둘지 정해야 한다. 메모리에만 두면 재시작 뒤에는 지금처럼 블록 전체를 다시 처리한다. 디스크에 두려면 로그나 파일 형식과 recovery 처리가 바뀐다.
- 재실행에서 B-tree를 건너뛰어도 되는지 확인한다. `was_interrupted` 재실행이 heap 페이지 상태를 보수적으로 다루는 이유(CBRD-28194 참고)와 충돌하지 않는지 본다.

## Acceptance Criteria

- 한 heap의 OOS 조회만 계속 실패하는 블록에서, 재실행이 같은 블록의 다른 heap과 B-tree vacuum을 반복하지 않는다(또는 ANALYSIS가 측정 근거로 "필요 없음"을 결론 내리고 닫는다).
- 조회가 다시 성공하면 실패했던 heap의 vacuum과 OOS 회수가 끝나고, 블록이 vacuumed로 표시된다.
- 재시작 뒤 동작과 디스크·로그 형식이 바뀌는 경우, 그 변경과 호환성이 문서화된다.

## Related

- 상위: [CBRD-26978](https://jira.cubrid.org/browse/CBRD-26978)
- 분리 원본: [CBRD-28276](https://jira.cubrid.org/browse/CBRD-28276) 체크리스트 2번
- 재실행 간격: [CUBRID/cubrid#9124](https://github.com/CUBRID/cubrid/pull/9124)
