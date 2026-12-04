이 이슈의 shell TC가 엔진 수정보다 먼저 develop에 머지되어, develop 기준 PR CI의 test_shell이 반복해서 실패했습니다. 경위는 CBRD-28623 댓글에 있고, 여기에는 CI 영향과 남은 조치를 정리합니다.

**경위**

- 2026-12-03 16:50 KST: TC PR [cubrid-testcases-private-ex#5352](https://github.com/CUBRID/cubrid-testcases-private-ex/pull/5352)가 develop에 머지되었습니다. `shell/_06_issues/_26_2h/cbrd_27240`를 추가하고 `shell/_40_guava/cbrd_26111` answer 5개에 `max_prepared_transactions` 줄을 추가했습니다.
- 엔진 PR [#8886](https://github.com/CUBRID/cubrid/pull/8886)은 아직 Open이고, develop에는 CBRD-27240 커밋도 `max_prepared_transactions` 파라미터도 없습니다.
- 2026-12-04 10:18 KST: [cubrid-testcases-private-ex#5404](https://github.com/CUBRID/cubrid-testcases-private-ex/pull/5404)로 TC와 answer 변경을 되돌렸습니다.

**CI 영향 (2026-12-03 12:30Z ~ 2026-12-04 05:00Z)**

- `cbrd_27240.sh`: CI run 44개에서 실패(PR 29개의 run 38개, develop 커밋 run 6개), 4회 통과. 통과 4회는 모두 #8886 자신의 CI입니다.
- 실패 내용은 매번 같습니다. 수정 전 엔진에서 prepared 브랜치가 트랜잭션 자리를 모두 차지합니다. 시나리오 1은 `prepared 1` 대신 `prepared 11`이 되고 `All transaction descriptors(11) are in use`로 접속과 재기동이 거절됩니다. debug 빌드는 이 FATAL 오류에서 abort하므로 core가 남습니다(CBRD-28623과 같은 스택).
- `cbrd_26111.sh`: 같은 기간에 실패한 47개 run 중 44개가 `cbrd_27240`과 같은 run이었습니다. 수정 전 엔진에는 없는 `max_prepared_transactions` 줄을 answer가 기대해서 실패했습니다.

**남은 조치**

1. 아래 PR의 TC 브랜치(`tc/pr-N`)는 되돌리기 전에 develop을 머지해서 아직 `cbrd_27240` TC와 수정된 `cbrd_26111` answer를 갖고 있습니다(2026-12-04 16:15 KST 기준). 이 PR들은 TC develop을 다시 머지할 때까지 같은 이유로 test_shell이 실패합니다. 실패해도 해당 PR의 변경 때문이 아닙니다.
   - #8672, #8783, #8811, #8832, #8851, #8911, #8914, #8915
2. `tc/pr-8886`에는 수정된 TC와 `cbrd_26111` answer가 그대로 있습니다. 엔진 PR #8886과 TC가 함께 머지되도록 순서를 맞춰 주십시오. TC를 엔진보다 먼저 다시 머지하면 같은 실패가 반복됩니다.
3. #8886이 머지된 뒤에도 그보다 오래된 develop을 base로 하는 PR에서는 이 TC가 실패합니다. 이 경우 PR을 develop에 rebase하면 해결됩니다.
