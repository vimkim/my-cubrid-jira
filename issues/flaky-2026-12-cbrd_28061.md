# [TC][flaky] cbrd_28061.sh: fault_injection_ids를 끈 직후 vacuum 스레드가 sysprm_find_fi_code_in_integer_list에서 core를 남긴다

`shell/_06_issues/_26_2h/cbrd_28061/cases/cbrd_28061.sh`

**한 줄 요약**: develop CI의 cbrd_28061 TC가 `SET SYSTEM PARAMETERS 'fault_injection_ids=0'` 직후 간헐적으로 cub_server core(vacuum 스레드, `sysprm_find_fi_code_in_integer_list`)로 실패하며, 이 실패가 여러 무관한 PR의 CI를 막고 있어 원인을 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: cbrd_28061이 같은 엔진·같은 TC에서 안정적으로 통과하게 하고, 이 core가 엔진 결함인지 TC가 쓰는 fault injection 사용법 문제인지 판정한다.

**이슈 수행 이유**: TC를 고친 뒤(TC 커밋 `f726b044d`, 2026-11-24)의 TC 버전에서 9일 동안 625회 통과, 7회 core(ERROR)가 관측되었다. 7회 모두 같은 콜스택이고 6개 PR과 PR이 없는 실행 1회에 걸쳐 나타나므로, 특정 PR의 변경으로 설명되지 않는다.

**영향**: 이 TC가 core로 실패하면 PR 작성자는 자기 변경과 무관한 실패를 조사하거나 재실행해야 한다. core가 디버그 빌드 전용 fault injection 경로에서만 나는지, 실제 서버에서도 시스템 파라미터 변경과 경합할 수 있는지는 아직 확인되지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 증상

TC 시나리오 1은 fault injection 코드 200002로 h2 insert를 실패시키고, 서버가 살아 있는지 확인한 뒤 다음 명령으로 fault injection을 끈다.

```
csql -u dba -c "set system parameters 'fault_injection_ids=0'" db28061
```

실패한 실행에서는 그 다음 insert가 서버 중단으로 abort되고, cub_server core가 남는다.

```
cbrd_28061-1 : OK  scenario 1: the server is up after the rollback of the allocation, and h2 has no rows
cbrd_28061-2 : NOK scenario 1: an insert into h2 after the rollback: h2 holds no rows after the insert, expected 11520: In the command from line 1, ERROR: Your transaction has been aborted by the system due to server failure or mode change.
cbrd_28061-3 : NOK scenario 2: the server is not running
SUMMARY     : [Core dumped in sysprm_find_fi_code_in_integer_list at src/base/system_parameter.c:11398]
```

7회 모두 콜스택이 같다(줄 번호만 빌드마다 다름).

```
#0 sysprm_find_fi_code_in_integer_list (prm_id=PRM_ID_FAULT_INJECTION_IDS, fi_code=500001)  system_parameter.c:11398
#1 fi_test (code=FI_TEST_LOG_MANAGER_RANDOM_EXIT_AT_END_SYSTEMOP)  fault_injection.c:352
#2 log_sysop_end_random_exit  log_manager.c:3988
#3 log_sysop_end_final (또는 log_sysop_end_begin)
...  log_sysop_commit
#12 heap_remove_page_on_vacuum  heap_file.c:3941
#13 vacuum_heap_page
#14 vacuum_heap
#15 vacuum_process_log_block
```

develop(`09a34bf50c`)의 `system_parameter.c:11398`은 `prm_get_integer_list_value()`로 얻은 정수 목록을 읽는 줄(`if (integer_list[i] == fi_code)`)이다. 정수 목록 파라미터 값을 바꾸는 경로는 기존 목록을 `free_and_init`으로 해제한다. 따라서 SET SYSTEM PARAMETERS가 목록을 해제하는 동안 vacuum 스레드가 같은 목록을 읽는다는 가설이 가능하지만, 아직 증명하지 않았다.

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- 고친 TC 버전(TC 파일 blob `bb1da1f56c`): 625 PASS, 7 ERROR(core), 1 FAIL
- TC 전체 기준 실패 44회 / PR 26개, 같은 엔진 커밋·같은 TC 커밋에서 PASS와 실패가 함께 나온 묶음 2개
- core 실행: PR 8585, 8693, 8702, 8800, 8815, 8885, PR 없는 실행 1회
- 같은 기간의 `NOK setup: h1 holds 11520 rows in 237 pages ...` 실패 36회는 TC를 고치기 전 버전(`23f37e87bd`)에서만 나왔고, TC 커밋 `f726b044d`(#5102)로 해결되었다. 이 이슈의 범위가 아니다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46852567204 (PR 8885, shard 16, 2026-12-02)
- https://github.com/CUBRID/cubrid/actions/runs/46839998635 (PR 8815, shard 42, 2026-12-02)
- https://github.com/CUBRID/cubrid/actions/runs/45644785939 (PR 없음, shard 16, 2026-11-25)

### ANALYSIS 확인 사항

- core의 signal은 무엇인가(해제된 메모리 접근인지, 다른 원인인지)? core 백업은 각 실행의 `ERROR_BACKUP`에 있다.
- SET SYSTEM PARAMETERS로 `fault_injection_ids`를 바꾸는 동안 다른 스레드가 `sysprm_find_fi_code_in_integer_list()`를 호출하면 해제된 목록을 읽을 수 있는가?
- 결함이 fault injection(디버그 빌드)에만 한정되는가, 아니면 다른 정수 목록 파라미터를 실행 중에 바꿀 때도 같은 경합이 생기는가?
- 엔진을 고치지 않는다면, TC가 fault injection을 끄기 전에 vacuum이 끝나기를 기다리는 방식으로 실패를 피할 수 있는가?

### 관련 이슈

- CBRD-28061 (Resolved): 이 TC가 검증하는 원래 결함. 이번 core는 다른 콜스택이다.
