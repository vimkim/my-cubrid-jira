"Analysis 결정" 2에서 후속으로 넘긴 커밋 postpone 경로(`oos_rv_reclaim_on_postpone ()`)는 [CBRD-28521](https://jira.cubrid.org/browse/CBRD-28521)에서 검토했고, 코드를 바꾸지 않고 By Design으로 닫았습니다.

- 재현: fault injection으로 vacuum REMOVE의 회수에 -1123을 내면 서버가 FATAL로 멈춥니다. 재시작 복구가 남은 회수를 끝내서 `Oos_num_recs` 가 60에서 0이 되었고, 남은 chain은 없었습니다.
- 유지 이유: vacuum worker가 300초 동안 빈 버퍼 프레임을 받지 못하는 상태라면 서버는 이미 쓸 수 없습니다. 그 자리에서 다시 시도하면 heap page write latch를 쥔 채 다시 기다리게 됩니다. SA 모드의 eager 삭제는 빈 버퍼를 시간 제한을 두고 기다리지 않으므로 -1123을 만나지 않습니다.
- 재시도 상한과 back-off는 [CBRD-28276](https://jira.cubrid.org/browse/CBRD-28276)에서 다룹니다. 그 결정이 postpone 경로에도 적용되면 CBRD-28521을 다시 엽니다.

자세한 근거는 CBRD-28521 댓글에 있습니다.
