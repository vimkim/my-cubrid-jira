[AI 작성] 이 문제를 gdb와 `LD_PRELOAD` 없이 재현해 결과를 공유드립니다. 클라이언트가 접속 중인 CAS를 SIGKILL로 죽이고 바로 재접속하는 일을 반복하면, broker가 모르는 CAS가 남습니다. CBRD-29136의 `cbrd_27950_cas.sh` 실패를 확인하다가 보았습니다.

**결과**

"남은 CAS"는 `cubrid broker stop` 뒤에도 살아 있던 `broker1_cub_cas_1` 의 수입니다. 1회는 접속 한 번에 CAS를 두 번 죽이는 것입니다.

| broker | 반복 횟수 | 남은 CAS |
|---|---|---|
| develop | 24회, 9회, 6회, 60회 (4번 실행) | 1개, 1개, 2개, 1개 |
| develop + [PR #9435](https://github.com/CUBRID/cubrid/pull/9435) | 387회 (2번 실행 합계), 60회 | 46개, 4개 |

- **#9435를 적용해도 이 문제는 계속됩니다.** #9435 broker에서는 모든 회차에서 클라이언트가 결과를 받았지만, 모르는 CAS는 계속 쌓였습니다.
- develop에서 24회, 9회, 6회에 끝난 실행은 그 회차에 broker가 멈춰 중단한 것입니다. 멈춘 상태는 CBRD-29136에 적었습니다.
- 남은 CAS가 48개일 때 `cubrid tranlist` 에는 항목이 없었습니다. 본문의 순서 A(남는 CAS에 DB 서버 연결이 없음)와 같은 모양입니다.

**재현 방법**

1. `cubrid_broker.conf` 의 `[%BROKER1]` 을 `MIN_NUM_APPL_SERVER=1`, `MAX_NUM_APPL_SERVER=1`, `KEEP_CONNECTION=AUTO`, `CCI_DEFAULT_AUTOCOMMIT=ON` 으로 두고, DB `testdb` 의 서버를 시작합니다.
2. cubrid-testcases-private-ex의 `shell/_06_issues/_26_2h/cbrd_27950/cbrd_27950_cas/cases/cci_step.c` 를 빌드합니다. `killcas` 명령이 자신이 접속한 CAS를 SIGKILL로 죽입니다.
3. `PORT` 에 broker1의 포트를 넣고 아래 스크립트를 실행합니다. 20초 안에 끝났습니다.

```bash
gcc -o cci_step cci_step.c -I$CUBRID/cci/include -L$CUBRID/cci/lib -lcascci
export LD_LIBRARY_PATH=$CUBRID/cci/lib:$LD_LIBRARY_PATH

cubrid broker start
for i in $(seq 1 60); do
  printf '%s\n' 'connect cci:CUBRID:localhost:'$PORT':testdb:::?login_timeout=8000 dba' \
    'sql SELECT 1' killcas 'sql SELECT 2' killcas 'sql SELECT 3' close | ./cci_step > out.txt
  [ $(grep -c '^ROW: ' out.txt) -eq 3 ] || { echo "round $i: no result"; cubrid broker status -f broker1; break; }
done
cubrid broker stop
sleep 1
echo "CAS left after broker stop: $(pgrep -f '^broker1_cub_cas_1' | wc -l)"
```

**본문과 다른 점 (코드를 읽고 추정)**

SIGKILL로 죽은 CAS는 `RESTART` 를 쓰지 못합니다. 그래서 감시 스레드는 본문의 `RESTART` 처리가 아니라, `BUSY` 인 CAS의 pid를 확인하는 곳(`broker.c` 1959행)에서 CAS를 다시 띄우는 것으로 보입니다. 배정 스레드의 `connect_srv ()` 와 겹치는 점은 같습니다. 두 곳을 함께 막아야 할 수 있습니다. 어느 스레드가 어느 CAS를 띄웠는지는 추적하지 않았습니다.

**환경**

CUBRID 11.5.0 64bit debug, Linux. `src/broker` 는 develop `6999c2b130` 과 같습니다. #9435는 같은 소스에 `6d54a28441` 의 변경만 더해 `cub_broker` 를 바꿔 넣었습니다. release 빌드는 시험하지 않았습니다.
