# [TC][flaky] cbrd_28922.sh: 서버를 SIGKILL로 멈춘 뒤 일부 csql 세션 출력에 연결 끊김 메시지가 없어 recovery 판정이 실패한다

`shell/_40_guava/cbrd_28922/cases/cbrd_28922.sh`

**한 줄 요약**: 2026-12-16에 추가된 cbrd_28922 TC가 같은 엔진·같은 TC에서 간헐적으로 실패하는데, 실패는 매번 "모든 세션이 서버를 잃었다"는 판정 하나뿐이고 데이터·인덱스·복구 검증은 모두 통과하므로, 이 판정이 기대하는 csql 오류 문구를 TC가 안정적으로 확인하도록 고칠 이슈다.

## Issue Triage

**이슈 수행 목적**: cbrd_28922가 같은 엔진·같은 TC에서 일관되게 통과하게 하고, recovery 시나리오에서 세션이 서버를 잃었는지를 csql이 출력하는 오류 문구의 종류와 무관하게 판정하게 한다.

**이슈 수행 이유**: TC가 추가된 2026-12-16부터 2026-12-17까지 develop 대상 CI에서 10회 실패, 133회 통과했다. 실패는 서로 다른 PR 9개에 흩어져 있고, 같은 엔진 커밋·같은 TC에서 실패와 통과가 함께 나온 묶음이 2개다(PR #9115 엔진 `8a2b894115`, PR #9327 엔진 `744dcfd4be`). 10회 모두 23개 판정 중 11번 하나만 NOK이고, 나머지 22개(복구 뒤 행·인덱스·checkdb 검증 포함)는 OK다.

**영향**: 무관한 PR의 shell CI가 이 TC로 실패해 작성자와 리뷰어가 조사하거나 재실행해야 한다. 실패한 판정은 엔진의 복구 결과가 아니라 클라이언트 출력의 문구를 확인하는 것이고, 복구 결과 검증은 실패한 실행에서도 모두 통과했으므로 CBRD-28922 변경의 제품 결함을 가리키는 근거는 아직 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### TC가 확인하는 내용

recovery 시나리오에서 csql 세션 16개가 `csql -u dba -i recovery.s<n>.sql` 로 r0~r3 테이블에 INSERT·UPDATE·DELETE 라운드를 반복한다. 모든 세션이 첫 라운드를 끝내고 커밋된 행이 2,000개 이상이 되면 TC가 `cub_server` 를 `kill -9` 로 멈추고, 세션 프로세스가 모두 끝나기를 기다린다. 그 다음 각 세션의 출력 파일에서 아래 두 문구 중 하나가 있는 파일 수를 세어 16이어야 OK로 판정한다.

```bash
lost=$(grep -lE "Server no longer responding|due to server failure or mode change" recovery.s*.out | wc -l)
verdict "recovery: every session lost the server during its load" $sessions $lost
```

두 문구는 각각 오류 -199(`ER_NET_SERVER_CRASHED`)와 -111(`ER_TM_SERVER_DOWN_UNILATERALLY_ABORTED`)의 메시지다.

### 증상

실패한 10회 모두 11번 판정만 NOK이고, 두 문구가 있는 세션 수가 15, 14, 10 중 하나로 실행마다 다르다. 서버는 정상적으로 다시 시작되고, 바로 뒤의 복구 검증(라운드별 행 수, 24개 인덱스, t_ddl, checkdb)과 sa_mode 시나리오는 모두 OK다.

```text
cbrd_28922-10 : OK  first_use: checkdb
cbrd_28922-11 : NOK recovery: every session lost the server during its load: expected [16], got [15]
cbrd_28922-12 : OK  recovery: the rows of the 113 answered rounds are as their sessions were told
cbrd_28922-13 : OK  recovery: each of the 24 indexes gives the rows that its table holds
...
cbrd_28922-18 : OK  recovery: checkdb
```

kill 직전과 직후의 실행 기록이다(run 49961253207). 16개 세션이 모두 첫 라운드를 끝냈고, kill 뒤 `wait` 가 모든 세션 프로세스의 종료로 끝났고, 서버도 목록에서 사라졌다.

```text
+ started=16
+ rows=2240
+ xkill_pid 74911
+ kill -9 74911
+ wait 79117 79118 ... 79132
+ wait_until 60 eval '[ -z "$(server_pid)" ]'
+ return 0
++ grep -lE 'Server no longer responding|due to server failure or mode change' recovery.s10.out ... recovery.s9.out
+ lost=15
```

실패 실행별 결과다.

| 실행 | PR | 두 문구가 있는 세션 | 응답받은 라운드 | kill 시점 커밋 행 |
|---|---|---|---|---|
| 49792797629 | #9077 | 15 / 16 | 144 | 2,688 |
| 49935357496 | #9294 | 14 / 16 | 128 | 2,324 |
| 49961253207 | #9115 | 15 / 16 | 113 | 2,240 |
| 49971392062 | #9224 | 10 / 16 | 135 | 2,688 |
| 49978457742 | #9115 | 15 / 16 | 144 | 2,744 |
| 50013787046 | #9184 | 15 / 16 | 133 | 2,520 |
| 50056198189 | #9327 | 14 / 16 | 128 | 2,464 |
| 50062789730 | #9284 | 15 / 16 | 139 | 2,688 |
| 50065232000 | #9329 | 15 / 16 | 124 | 2,380 |
| 50108558815 | #9312 | 15 / 16 | 120 | 2,268 |

TC는 끝날 때 `cleanup` 에서 `*.out` 을 지우고, 11번 판정의 NOK 메시지에도 세션 출력을 붙이지 않는다. 그래서 두 문구가 없는 세션이 실제로 무엇을 출력했는지는 CI 결과에 남아 있지 않다.

### 원인 추정

csql은 `-i` 모드에서 오류가 나면 그 오류를 출력하고 나머지 문장을 실행하지 않는다. 출력하는 오류는 서버가 죽은 순간에 그 세션이 하던 클라이언트 작업에 따라 달라진다. 예를 들어 커밋 뒤 다음 문장을 컴파일하면서 클래스 정보를 서버에서 다시 읽는 중이었다면, 이름 해석(`pt_resolve_names` 계열)에서 네트워크 오류가 "정의되지 않은 이름" 같은 의미 분석 오류로 보고될 수 있다. 세션이 서버를 잃었다는 사실은 같아도 출력 문구는 두 패턴과 다를 수 있으므로, 11번 판정은 kill 시점의 타이밍에 따라 결과가 바뀐다. 이 추정은 세션 출력이 남아 있지 않아 아직 직접 확인하지 못했다.

### 발생 빈도 (2026-12-04 ~ 2026-12-18, develop 대상 CI)

- 실패 10회, 통과 133회(TC 추가일 2026-12-16 이후 전체), 실패 PR 9개
- 모든 실패는 develop TC 브랜치에서 나왔고, 이 TC 파일을 바꾼 커밋은 추가 커밋 `b8ae9b948` 하나뿐이다. 실패한 실행은 모두 실패 TC가 2~4개인 작은 실행이다
- 같은 엔진·같은 TC에서 실패와 통과가 함께 나온 묶음 2개
  - PR #9115, 엔진 `8a2b894115`: 실패 run 49961253207, 49978457742 / 통과 run 49972423733
  - PR #9327, 엔진 `744dcfd4be`: 실패 run 50056198189 / 통과 run 50069145196 (같은 빌드의 실패 TC 재실행)

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/49961253207 (PR #9115, shard 40, 2026-12-17)
- https://github.com/CUBRID/cubrid/actions/runs/49978457742 (PR #9115, shard 00, 2026-12-17)
- https://github.com/CUBRID/cubrid/actions/runs/49971392062 (PR #9224, shard 43, 2026-12-17, 6개 세션에 문구 없음)
- https://github.com/CUBRID/cubrid/actions/runs/50056198189 (PR #9327, shard 05, 2026-12-17)

### ANALYSIS 확인 사항

- 두 문구가 없는 세션은 무엇을 출력했는가? 실패할 때 해당 세션의 `recovery.s<n>.out` 마지막 몇 줄을 NOK 메시지에 남기면 확인할 수 있다.
- 그 출력이 서버 연결 끊김을 다른 문구로 보고한 것이라면, 세션이 서버를 잃었는지를 문구 대신 다른 방법(예: 각 csql의 종료 코드가 0이 아님, kill 뒤에 응답받은 라운드가 없음)으로 판정할 수 있는가?
- 출력에 오류가 전혀 없거나 클라이언트 비정상 종료 흔적이 있다면 TC 문제가 아니므로 CBRD 이슈로 넘겨야 한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- CBRD-28922: 이 TC를 추가한 원 이슈(B-tree 루트 헤더 키 타입의 반복 해석 제거, Resolved)
- 중복 검색: `CBRD`, `CUBRIDQA` 에서 "cbrd_28922"로 검색한 결과 이 실패를 다루는 이슈는 없다
