**Triage 결론: 코드를 바꾸지 않고 By Design으로 닫는다.**

커밋 postpone 경로의 OOS 회수가 -1123에서 서버를 멈추는 것은 재현했다. 그러나 재시작 복구가 남은 회수를 끝내므로 데이터와 공간에 남는 피해가 없다. 또 이 경로가 실제로 -1123을 만나려면 서버가 이미 쓸 수 없는 상태여야 한다. fail-stop(OOS-ADR-0008)을 유지한다.

## 재현 (develop `95d0fdc4cc`, debug 빌드)

- 단위 시험 `OosReclaimTest.TimedOutWaitInTheReclaimOfACommittedIntentStillFailStops` 가 통과했다. postpone 경로는 -1123에서 정지하도록 되어 있다.
- 실서버(`enable_string_compression=no`)에서 다음 순서로 실행했다.
  1. 40000자 값 20행을 넣는다(행마다 3 chunk, `Oos_num_recs` 60).
  2. `set system parameters 'fault_injection_ids=1000000'` (`FI_TEST_OOS_RECLAIM_HEAD_FIX_TIMEOUT`)
  3. `delete from t` 와 commit을 하고, 로그 블록을 닫도록 filler 행을 넣는다.
- 결과: 약 2초 뒤 `LOG FATAL ERROR: oos_reclaim: committed reclaim failed with error -1123` 로 서버가 멈췄다. 스택은 `vacuum_heap_record` → `vacuum_oos_sysop_commit_collecting_emptied_pages` → `log_sysop_commit` → `log_execute_run_postpone` → `oos_rv_reclaim_on_postpone` → `oos_reclaim_fail_stop` 이다.
- fault injection 없이 다시 시작했다. 재시작 복구가 끝난 뒤 `Oos_num_recs` 는 60에서 0이 되었고, `count(*)` 는 0이었다. 남은 chain은 없었다.

## 판단 근거

1. **복구가 회수를 끝낸다.** 영향은 서버 재시작 시간과 HA failover이다. 데이터 손상이나 OOS 공간 누수는 없다(위 재현).
2. **이 경로에서 -1123이 나려면 서버가 이미 멈춘 상태여야 한다.** vacuum worker는 빈 버퍼를 우선해서 받는 대기자이다. 이 대기자도 300초(`page_latch_timeout_in_msecs`) 동안 빈 버퍼 프레임을 받지 못하면, 새 페이지가 필요한 다른 트랜잭션도 모두 300초씩 기다리다 실패한다. 재시작은 버려진 버퍼 프레임도 함께 돌려받는다. 지금까지 확인한 고갈 원인은 [CBRD-28379](https://jira.cubrid.org/browse/CBRD-28379)(Resolved)와 [CBRD-28378](https://jira.cubrid.org/browse/CBRD-28378)에서 다룬다. 이 경로에서 FATAL을 실제로 관찰한 적은 없다.
3. **대안이 더 나쁘다.** 그 자리에서 다시 시도하면 vacuum이 heap page write latch를 쥔 채 매번 최대 300초씩 다시 기다린다. 서버를 멈추는 대신 그 heap 페이지를 오래 막게 되고, OOS-ADR-0008 개정도 필요하다.
4. **실제로 노출된 경로는 vacuum REMOVE 하나다.** 이슈 설명의 범위보다 좁다.
   - SA 모드의 eager 삭제는 -1123을 만나지 않는다. 빈 버퍼를 시간 제한을 두고 기다리는 코드는 `SERVER_MODE` 에만 있다([page_buffer.c](https://github.com/CUBRID/cubrid/blob/95d0fdc4ccc8896717d4ef21d7399a975ab01d36/src/storage/page_buffer.c#L8966-L9071)). SA 모드는 페이지를 flush하고 victim을 다시 찾는다.
   - 서버 모드의 eager 경로는 MVCC를 쓰지 않는 클래스(catalog)에만 해당한다([heap_oos.cpp](https://github.com/CUBRID/cubrid/blob/95d0fdc4ccc8896717d4ef21d7399a975ab01d36/src/storage/heap_oos.cpp#L1084-L1089)).

## 후속

- 일시적 오류가 오래 계속될 때의 재시도 상한과 back-off는 [CBRD-28276](https://jira.cubrid.org/browse/CBRD-28276)에서 다룬다. 그 결정이 postpone 경로에도 적용되면 이 이슈를 다시 연다.
- OOS-ADR-0008과 OOS-CONTEXT §4는 바꾸지 않는다. postpone 경로의 fail-stop은 지금 문구 그대로이다.
