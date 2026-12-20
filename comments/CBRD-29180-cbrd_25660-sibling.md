`cbrd_25660.sh`도 CBRD-29147(#9332) 머지 뒤 같은 계열로 간헐 실패한다(2026-12-21 확인).

`shell/_39_fig_cake/cbrd_25660/cases/cbrd_25660.sh`

- #9332 머지(2026-12-18 07:03 UTC) 전 3,136회는 모두 통과했고, 이후 149회 중 4회 실패했다. 실패에는 develop 수동 실행 1회(run 50325822668)가 포함된다. PR #9338 run 50464688503에서는 같은 run의 재시도가 통과했다.
- 4번 시나리오가 `cub_server`를 `kill -9`로 끄고 `cub_pl` 종료만 기다린 직후, 5번 시나리오의 `cubrid server start db25660_1`이 "cubrid server 'db25660_1' is running."을 출력하고 서버를 시작하지 않는다. master가 방금 죽은 서버를 아직 목록에서 빼지 않아 시작을 건너뛴 것으로 보인다. 이어지는 `cubrid server restart`는 정상 동작한다.
- #9332는 `cubrid server stop` 뒤에만 `wait_server_unlisted()`로 기다리고, SIGKILL 뒤 바로 시작하는 경로에는 대기가 없다. bug_bts_15330과 증상(시작 실패 대 시작 건너뜀)은 다르지만, 강제 종료 직후 재시작을 제품이 처리할지 TC가 기다릴지라는 같은 질문에 속한다.
- 실패 예시: https://github.com/CUBRID/cubrid/actions/runs/50325822668 (develop, shard 20, 2026-12-18), https://github.com/CUBRID/cubrid/actions/runs/50266339461 (PR #9279, shard 24, 2026-12-18)
