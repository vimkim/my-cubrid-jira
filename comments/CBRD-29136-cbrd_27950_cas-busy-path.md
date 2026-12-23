[AI 작성] CI의 `cbrd_27950_cas.sh` 가 이 이슈와 같은 증상으로 실패하고 있어 공유드립니다. BUSY CAS가 죽는 경로도 함께 확인해 주시기를 요청드립니다.

**증상**

이 TC는 CAS가 1개인 브로커(`MIN_NUM_APPL_SERVER=1`, `MAX_NUM_APPL_SERVER=1`)에서, CCI 클라이언트가 자신이 연결된 CAS를 SIGKILL로 죽인 뒤 다시 접속합니다. 대부분 통과하지만, 가끔 CAS를 죽인 뒤 그 클라이언트와 이후의 클라이언트가 모두 결과 행을 받지 못합니다. TC가 `cubrid broker stop` 과 `start` 를 실행한 뒤에는 나머지 검사가 모두 통과합니다.

**실패한 CI 실행 (2026-12-23, PR 8개에서 1건씩)**

| PR | CI 실행 | 처음 실패한 곳 | 실패한 검사 수 |
|---|---|---|---|
| #9417 | [51237692173](https://github.com/CUBRID/cubrid/actions/runs/51237692173) | 시나리오 6 | 4 |
| #9341 | [51279764632](https://github.com/CUBRID/cubrid/actions/runs/51279764632) | 시나리오 3 | 28 |
| #9083 | [51283616229](https://github.com/CUBRID/cubrid/actions/runs/51283616229) | 시나리오 6 | 4 |
| #9450 | [51289938561](https://github.com/CUBRID/cubrid/actions/runs/51289938561) | 시나리오 3 | 28 |
| #9389 | [51317456251](https://github.com/CUBRID/cubrid/actions/runs/51317456251) | 시나리오 3 | 20 |
| #9469 | [51323301106](https://github.com/CUBRID/cubrid/actions/runs/51323301106) | 시나리오 3 | 19 |
| #9473 | [51332960328](https://github.com/CUBRID/cubrid/actions/runs/51332960328) | 시나리오 5 | 12 |
| #9447 | [51367289815](https://github.com/CUBRID/cubrid/actions/runs/51367289815) | 시나리오 5 | 12 |

#9389의 엔진 커밋 `f4e2bbed7f` 는 위 실행에서 실패했지만 [다른 실행](https://github.com/CUBRID/cubrid/actions/runs/51342282091)에서는 통과했습니다.

**확인 요청**

이 이슈의 문제 1은 IDLE CAS가 죽는 경우이고, 본문에는 BUSY CAS가 SIGKILL로 죽으면 다시 뜬다고 적혀 있습니다. 그런데 이 TC가 죽이는 것은 클라이언트가 연결된 CAS입니다. CBRD-28585의 2026-12-23 댓글 3절에는 BUSY였던 칸이 "없는 프로세스의 pid, IDLE"로 남는 경로가 나옵니다.

1. 클라이언트가 연결된 BUSY CAS가 SIGKILL로 죽고 곧바로 재접속이 올 때도 같은 상태로 멈출 수 있는지 확인 부탁드립니다.
2. 그렇다면 [PR #9435](https://github.com/CUBRID/cubrid/pull/9435)로 이 TC의 실패도 해결되는지 확인 부탁드립니다.

**확인되지 않은 것**

- 이번 실패가 위의 BUSY 경로인지는 확인되지 않았습니다. CI에 broker 로그와 실패 당시의 `cubrid broker status` 가 남아 있지 않고, 로컬에서 재현하지도 않았습니다.
- PR #9435가 이 TC까지 고치는지도 확인되지 않았습니다. #9435의 [CI 실행](https://github.com/CUBRID/cubrid/actions/runs/51302331895)에서 이 TC는 통과했지만, 간헐적인 실패라 한 번의 통과로는 판단할 수 없습니다.
- CBRD-29311(두 스레드가 같은 CAS를 따로 다시 띄우는 문제)과의 관련도 의심일 뿐, 확인된 것은 아닙니다.
