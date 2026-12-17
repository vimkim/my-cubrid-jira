# [TC][flaky] cbrd_28171.sh: 300회 INSERT 안에 래치 승격 타임아웃(-76)이 재현되지 않으면 경로를 검증하지 못했다며 실패한다

`shell/_06_issues/_26_2h/cbrd_28171/cases/cbrd_28171.sh`

**한 줄 요약**: CBRD-28171 회귀 TC인 `cbrd_28171.sh`는 동시 읽기 부하로 래치 승격 타임아웃(-76)을 확률적으로 일으키는데, 300회 INSERT 안에 이 경합이 한 번도 나오지 않으면 서버가 정상이어도 NOK를 내므로, 경합 재현 여부에 따라 같은 빌드에서 결과가 갈리는 TC를 안정화할 이슈다.

## Issue Triage

**이슈 수행 목적**: `cbrd_28171.sh`가 같은 엔진·같은 TC에서 일관된 결과를 내게 한다. 경합이 재현되지 않은 실행을 결함으로 판정하지 않거나, 경합이 충분히 재현되도록 TC를 고친다.

**이슈 수행 이유**: 2026-12-04 ~ 2026-12-17 develop 대상 CI에서 실패 1회 / 통과 약 900회다. PR #9327의 같은 엔진 `d1b806b206` 빌드에서 전체 실행(run 50075205235)은 실패하고 같은 빌드의 실패 TC 재실행(run 50088179447)은 통과했다. 실패 메시지가 직접 "경로를 검증하지 못했다"고 적고 있고, 서버는 끝까지 살아 있었다.

**영향**: PR 작성자와 리뷰어가 엔진 변경과 무관한 `test_shell` 실패를 확인하고 재실행해야 한다. 이 실패는 CBRD-28171 회귀(서버 abort)가 아니라 재현 조건 미달이므로, 엔진 결함을 가리키는 근거는 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### TC가 확인하는 내용

8개 세션이 `t1`에 인덱스 중첩 루프 조회를 반복해 페이지를 읽기 래치로 잡는 동안, 다른 세션이 `set transaction lock timeout 0`으로 INSERT를 한 건씩 최대 300회 보낸다. 서버는 `call_stack_dump_activation_list=-76`으로 -76마다 호출 스택을 오류 로그에 남기고, TC는 스택에 `pgbuf_promote_read_latch`가 있는 -76만 승격 타임아웃으로 센다. 3회가 모이면 반복을 멈춘다. 서버가 살아 있고 승격 타임아웃이 1회 이상이면 OK다. TC 설명에 따라 승격 타임아웃이 0회이면 "경로를 거치지 않고 통과하지 않도록" NOK를 낸다.

### 증상

실패한 실행은 300회 INSERT를 모두 보냈다. 그중 5회(215, 220, 227, 230, 290번째)는 `timed out waiting on WRITE on page`로 실패했지만, 서버 오류 로그에서 `pgbuf_promote_read_latch` 스택을 가진 -76은 0회로 집계됐다. 서버 프로세스는 시작할 때와 같았다(중단 없음).

```text
cbrd_28171-1 : NOK server_alive_after_promote_timeout : no insert reached the promotion timeout (-76) in 300 inserts, the path was not tested

+ hits=0
+ echo 'promotion timeouts (-76 with pgbuf_promote_read_latch in the server stack): 0, inserts: 300'
+ '[' 41058 '!=' 41058 ']'
+ '[' 0 -eq 0 ']'
+ write_nok 'server_alive_after_promote_timeout : no insert reached the promotion timeout (-76) in 300 inserts, the path was not tested'
```

실패 실행 시간은 35.1초로, 통과 실행 시간 중앙값 27.8초보다 길다. 통과 실행은 보통 승격 타임아웃 3회를 채우고 300회 전에 반복을 멈춘다.

### 발생 빈도 (2026-12-04 ~ 2026-12-17, develop 대상 CI)

- 실패 1회 / 통과 약 900회, strict flaky 묶음 1건(PR #9327, 엔진 `d1b806b206`)
- TC는 2026-12-09(`c0161484d`)에 추가된 뒤 바뀌지 않았다.
- 같은 실행(run 50075205235)에서 다른 shard의 `bug_bts_7666.sh`, `cbrd_26860.sh`도 실패했다. 서로 다른 runner에서 돌았고 서버 중단 흔적은 없어, 공통 원인을 보여 주는 근거는 찾지 못했다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/50075205235 (PR #9327, shard 47, 2026-12-17)
- 통과(같은 빌드 재실행): https://github.com/CUBRID/cubrid/actions/runs/50088179447 (PR #9327, 2026-12-17)

### ANALYSIS 확인 사항

1. 승격 타임아웃이 재현되지 않은 실행을 NOK로 둘지, 재현 실패를 따로 표시하고 결함 판정에서 뺄지 정한다.
2. NOK로 둔다면 재현 확률을 높이는 방법(INSERT 횟수 대신 시간 기준 반복, 읽기 세션 수 증가, 재시도)을 검토한다.
3. 실패 실행에서 나온 5회의 -76이 승격이 아닌 다른 WRITE 래치 대기에서 나온 것인지, 아니면 승격 스택이 오류 로그에 기록되기 전에 집계해 놓친 것인지 확인한다. 후자라면 TC의 집계 방식(-539 오류로 로그를 밀어내는 방식)을 고친다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- CBRD-28171: 이 TC가 검증하는 원래 결함(Resolved). 이번 실패는 이 결함의 재발이 아니다.
- 중복 검색(`CBRD`, `CUBRIDQA`)에서 이 TC의 간헐 실패를 다루는 이슈는 찾지 못했다.
