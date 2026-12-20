같은 디렉터리의 `with_ddl_2.sh`도 같은 구조로 간헐 실패한다(2026-12-21 확인).

`shell/_35_cherry/issue_21654_server_side_loaddb/with_ddl_2/cases/with_ddl_2.sh`

- 2026-12-07 ~ 12-20 develop 대상 CI에서 실패 5회 / 통과 1,407회이고, 실패는 모두 2026-12-17 이후 PR 5개(#9323, #9329, #9348, #9127, #9283)다. 같은 엔진에서 통과와 실패가 함께 나온 묶음이 3건 있다(PR #9329, #9348, #9127). 2026-10-14 ~ 12-16에 기록된 3,104회는 모두 통과했다.
- 실패 5건 모두 scenario 2(`create index idx_foo_all`)만 NOK다. 서버측 loaddb와 겹쳐 시스템에 의해 중단돼야 하는 DDL이 `Execute OK`로 성공했다. scenario 1과 3은 answer가 `Execute OK`라 loaddb가 먼저 끝나도 통과한다.
- `with_dml_2.sh`와 같은 `wait_loaddb_start` 함수와 `-i tdb_indexes` 경로를 쓴다. 실패 실행 시간(23.7 ~ 31.9초)은 통과 분포의 하위 3.3% 안이고, 통과 실행 시간 중앙값은 2026-12-14 39.4초에서 12-20 26.2초로 줄었다.
- 실패 예시: https://github.com/CUBRID/cubrid/actions/runs/50253666752 (PR #9348, shard 43, 2026-12-18), https://github.com/CUBRID/cubrid/actions/runs/50558910604 (PR #9127, shard 21, 2026-12-20)

TC를 고칠 때 `with_ddl_2.sh`도 함께 확인해 주세요.
