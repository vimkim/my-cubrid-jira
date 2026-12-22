# [TC][flaky] bug_bts_825.sh: csql이 앞 명령을 처리하는 동안 보낸 ;exit가 출력에 한 줄 더 찍혀 실패한다

`shell/_06_issues/_11_1h/bug_bts_825/cases/bug_bts_825.sh`

**한 줄 요약**: `bug_bts_825.sh`의 expect 스크립트가 csql의 응답을 끝까지 기다리지 않고 `;exit`를 보내, 가끔 터미널이 되돌려 준 `;exit` 한 줄이 결과에 섞여 답지와 달라지므로, 입력 시점을 안정화할 이슈다.

## Issue Triage

**이슈 수행 목적**: `bug_bts_825.sh`가 csql의 처리 속도와 관계없이 같은 엔진·같은 TC에서 일관된 결과를 내게 한다.

**이슈 수행 이유**: 2026-12-08 ~ 2026-12-22 develop 대상 CI에서 실행 8개가 실패하고 1,352개가 통과했다. 실패는 서로 관계없는 PR 7개와 develop 수동 실행 1개에서 났고, 8개 모두 차이가 `;exit` 한 줄뿐이다. PR #9390의 run 51003810914에서는 같은 빌드가 한 번 실패하고 한 번 통과했다.

**영향**: PR 작성자와 리뷰어가 엔진 변경과 무관한 `test_shell` 실패를 확인하고 재실행해야 한다. 질의 계획, 질의 결과, 오류 메시지는 답지와 같으므로 이 실패는 제품 결함을 가리키지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### 증상

결과 파일에 `;x` 다음 줄로 `;exit`가 더 들어 있다. 나머지 줄은 모두 같다.

```text
csql> ;x                                csql> ;x
;exit                                 <

In the command from line ?,             In the command from line ?,

ERROR: Too few input host variables provided.
```

### 원인

`PrintInfo.exp`는 다음 순서로 입력을 보낸다.

```text
expect "csql>"
send "$STATEMENT\r"
sleep 2
expect "csql>"
send ";x\r"
expect "csql>"
send ";exit\r"
```

- `$STATEMENT`는 줄바꿈이 두 번 들어간 세 줄짜리 입력이라, csql이 `csql>` 프롬프트를 여러 번 출력한다.
- `expect "csql>"`는 아직 읽지 않은 앞쪽 프롬프트와도 맞는다. 그래서 마지막 `expect`가 `;x`의 처리가 끝나기 전에 바로 통과하고 `;exit`를 보낼 수 있다.
- csql이 `;x`를 처리하는 중에 도착한 입력은 터미널이 그대로 되돌려 출력한다. 이 줄이 프롬프트 없는 `;exit`로 남는다.

입력 시점은 로그에 남지 않으므로, 위 순서는 스크립트와 실패 출력의 모양에서 판단한 것이다.

### 발생 빈도 (2026-12-08 ~ 2026-12-22, develop 대상 CI)

- 실패 8회 / 통과 1,352회(실패율 약 0.6%)
- 실패한 PR: #9017, #9052, #9093, #9222, #9330, #9369, #9390. 그 밖에 develop 수동 실행 1회
- 답지는 2026-10-28 이후 바뀌지 않았다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/51095279652 (develop `eae67ac7d9`, shard 42, 2026-12-22)
- https://github.com/CUBRID/cubrid/actions/runs/51059291267 (PR #9369, shard 31, 2026-12-22)
- https://github.com/CUBRID/cubrid/actions/runs/51003810914 (PR #9390, shard 30, 2026-12-22, 같은 실행에서 통과 기록도 있음)

### ANALYSIS 확인 사항

1. `;x`의 결과 문구(예: `command(s) successfully processed.`)까지 기다린 뒤 `;exit`를 보내면 충분한지 확인한다.
2. 화면 입력을 흉내 내는 대신 입력 파일로 csql을 실행해도 원래 결함을 확인할 수 있는지 검토한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- 중복 검색(`CBRD`, `CUBRIDQA`)에서 이 TC의 간헐 실패를 다루는 이슈는 찾지 못했다.
