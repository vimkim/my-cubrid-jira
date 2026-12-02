# [TC][flaky] cbrd_24642.sh: 잘못된 비밀번호 로그인의 expect 로그에서 오류 문장 끝의 마침표나 줄바꿈이 빠진다

`shell/_06_issues/_23_1h/cbrd_24642/cases/cbrd_24642.sh`

**한 줄 요약**: develop CI의 cbrd_24642 TC가 간헐적으로 실패하며, 실패할 때마다 잘못된 비밀번호로 접속한 expect 로그에서 `ERROR: Invalid username or password.`의 마침표나 뒤의 빈 줄이 빠져 정답 파일과 다르므로, 그 원인을 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: cbrd_24642가 같은 엔진, 같은 TC에서 안정적으로 통과하게 한다.

**이슈 수행 이유**: 최근 14일 동안 11회 실패했다(통과 803회). 실패는 PR 7개와 PR이 없는 develop 실행에 흩어져 있고, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음이 1개다. 실패는 모두 검사 2의 같은 줄에서 난다.

**영향**: 무관한 PR의 CI와 develop 실행이 이 TC로 실패해 재실행이나 조사가 필요하다. 출력 내용(오류 메시지)은 매번 같아 보이며, 로그에 기록된 위치만 다르다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

`stored_procedure=yes`로 설정한 DB에 비밀번호가 있는 사용자를 만든 뒤, expect 스크립트(`test_login.exp`)로 `csql -S`에 접속한다. 올바른 비밀번호(검사 1)와 잘못된 비밀번호(검사 2)의 expect 로그를 정답 파일과 비교한다.

### 증상

검사 2에서 로그의 마지막 부분이 정답과 다르다. 마침표가 빠지는 경우와 마지막 빈 줄이 빠지는 경우가 있다.

```
cbrd_24642-2 : NOK
diff test_login.log test_login2.answer failed
ERROR: Invalid username or password			      \	ERROR: Invalid username or password.
							      >
```

```
ERROR: Invalid username or password.				ERROR: Invalid username or password.
							      >
```

### 원인 후보 (스크립트 읽기, 미검증)

`test_login.exp`는 잘못된 비밀번호를 보낸 뒤 `expect "Invalid username or password"`(마침표 없음)로 매칭하고, 곧바로 `log_file;`로 로그 기록을 끝낸다. 매칭된 문자열 뒤의 `.`과 줄바꿈은 그 시점에 expect가 이미 읽어 둔 경우에만 로그에 남는다. 따라서 csql 출력이 몇 번에 나뉘어 도착하는지에 따라 로그 끝이 달라질 수 있다.

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- 실패 11회 / PR 7개 + PR 없는 develop 실행, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 1개
- 예: 엔진 `5cb20c41b5`(PR 8790)에서 run 46359262461과 46389869680이 모두 실패했다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46449949638 (PR 없음, shard 17, 2026-11-30)
- https://github.com/CUBRID/cubrid/actions/runs/46359262461 (PR 8790, shard 08, 2026-11-30)
- https://github.com/CUBRID/cubrid/actions/runs/45957571245 (PR 8748, shard 14, 2026-11-27)

### ANALYSIS 확인 사항

- 위 원인 후보가 맞는가? expect가 매칭 직후 `log_file`을 닫을 때 버퍼에 남은 출력이 로그에 기록되지 않는 것을 확인해야 한다.
- 맞다면 TC를 고치는 방법(전체 문장과 줄바꿈까지 매칭한 뒤 로그를 닫는 것, `expect eof` 뒤에 로그를 닫는 것 등)을 정한다.
