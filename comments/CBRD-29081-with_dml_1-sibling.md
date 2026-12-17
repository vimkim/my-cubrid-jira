같은 디렉터리의 형제 TC `shell/_35_cherry/issue_21654_server_side_loaddb/with_dml_1/cases/with_dml_1.sh`도 같은 방식으로 실패해 이 이슈에서 함께 다룬다.

`with_dml_1.sh`는 `with_dml_2.sh`와 같은 시나리오(서버측 loaddb 1,000,000행 적재 중 csql DML)를 auto_increment 컬럼으로 돌리며, `wait_loaddb_start` 대기 횟수만 20회로 다르다. 2026-12-03 이후 실패 2회 모두 scenario 1(`with_dml_1-1`부터 `with_dml_1-4`까지)은 통과하고 scenario 2의 `with_dml_1-5`, `with_dml_1-6`이 같은 diff로 실패했다. 첫 `delete`가 중단되지 않고 성공해 `count(*)`가 999999가 됐다.

```text
with_dml_1-5 : NOK
diff data3.answer data3.log failed
                                                              | 1 row affected. ( sec)
In the command from line ?,                                   <
ERROR: Your transaction (index , DBA@) has been unilaterally  <
               1000000                                      |          999999
with_dml_1-6 : NOK
diff data4.answer data4.log failed
               1000000                                      |          999999
            1  'abc1'                                       <
```

| run | PR | shard | 완료(UTC) | 엔진 | TC 실행 시간 |
|---|---|---|---|---|---|
| 49933671418 | #9225 | 09 | 2026-12-17 00:23 | `5080b4bbba` | 22.7초 |
| 50132808368 | #9331 | 39 | 2026-12-17 19:43 | `40b839a8eb` | 22.6초 |

PR #9331의 같은 엔진 `40b839a8eb` 빌드를 재실행한 run 50144631062에서는 통과했다(23.9초). 2026-12-03 이후 통과 1,561회의 실행 시간은 22.3~61.3초(중앙값 29.8초)이고, 실패한 두 실행은 가장 빠른 축에 속한다. `with_dml_2.sh`와 마찬가지로 loaddb가 DML보다 먼저 끝난 실행에서 실패한 것으로 보인다.

- https://github.com/CUBRID/cubrid/actions/runs/49933671418
- https://github.com/CUBRID/cubrid/actions/runs/50132808368
- https://github.com/CUBRID/cubrid/actions/runs/50144631062 (통과, 같은 빌드 재실행)
