# [CI] CBRD-29147 이후 bug_bts_15330 이 강제 종료한 서버를 바로 다시 시작하지 못해 간헐 실패한다

`shell/_06_issues/_14_2h/bug_bts_15330/cases/bug_bts_15330.sh`

**한 줄 요약**: 2026-12-18 develop에 CBRD-29147(#9332)이 머지된 뒤, bug_bts_15330 TC가 `cub_server`와 `cub_master`를 `kill -9`로 끈 직후 `cubrid server start`가 실패하는 일이 4번에 1번꼴로 생긴다. 원인을 확인하고, 강제 종료 직후의 서버 재시작을 제품이 처리해야 하는지, TC가 기다려야 하는지 정하는 이슈다.

## Issue Triage

**이슈 수행 목적**: 서버가 비정상 종료된 직후 `cubrid server start`로 다시 시작할 때 결과가 안정적이어야 한다. 시작이 실패한다면 사용자가 이유를 알 수 있어야 하고, bug_bts_15330이 develop CI에서 다시 안정적으로 통과해야 한다.

**이슈 수행 이유**: CBRD-29147이 들어간 develop을 합친 CI 실행 23번 중 6번이 같은 단계에서 실패했다. CBRD-29147이 없는 실행 252번은 모두 통과했다. TC 파일은 이 기간에 바뀌지 않았다.

**영향**: 이 TC와 관계없는 PR의 필수 체크 `test_shell`이 실패하여, 작성자가 재실행하거나 원인을 조사해야 한다. 2026-12-18 하루 동안 PR 6개가 영향을 받았다. 운영 환경에서 서버가 비정상 종료된 직후 스크립트가 바로 다시 시작할 때도 같은 실패가 생길 수 있다. 이 가능성은 아직 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### TC가 확인하는 내용

bug_bts_15330은 복구(recovery)를 검사한다. 순서는 다음과 같다.

1. `data_buffer_size=2G`로 DB를 만들고 서버와 브로커를 시작한다.
2. JDBC로 60초 동안 부하를 준다.
3. `cub_server`와 `cub_master`를 `kill -9`로 끈다.
4. master 포트가 풀릴 때까지 기다린다.
5. `cubrid server start`로 다시 시작한다.

5단계의 종료 코드가 0이 아니면 `Test Fail: recovery`로 실패한다.

### 증상

실패한 6번 모두 5단계에서 실패했다. 5단계 직전의 프로세스 목록도 6번 모두 같다. `kill -9`로 끈 `cub_server`가 아직 끝나지 않은 상태(`Z`, defunct)이고, 그 서버가 띄운 `cub_pl`이 살아 있다. `cub_master`는 없다.

```
root  23041  502  0.0         0      0 ?  Zsl  19:08  5:16 [cub_server] <defunct>
root  23044  0.6  0.0  20423264  62196 ?  Ssl  19:08  0:00 cub_pl db15330
...
start recovery
bug_bts_15330-1 : NOK Test Fail: recovery
```

TC는 `cubrid server start`의 출력을 `start.log`에 쓰는데, CI가 이 파일과 서버 오류 로그를 보관하지 않는다. 그래서 서버 시작이 어떤 오류로 실패했는지는 확인하지 못했다.

### CBRD-29147과의 관계

`cubrid server start`는 master가 없으면 master를 먼저 띄우고(`process_master ()`), master가 포트를 열었는지 확인한 뒤 서버를 띄운다.

- CBRD-29147 전: master를 띄운 뒤 `sleep (1)` 후 처음 확인한다. 서버 시작은 빨라야 약 1초 뒤에 시작된다.
- CBRD-29147 후: 100 ms마다 확인한다. master가 빨리 뜨면 서버 시작이 약 0.9초 일찍 시작된다.

이 차이로, 강제 종료된 이전 `cub_server`가 아직 끝나는 중일 때 새 서버가 시작되는 것으로 추정한다. CBRD-29147 전에는 1초 대기가 이 구간을 가렸을 수 있다. 이 추정은 실패 시점과 프로세스 목록에 근거하며, 서버 쪽 오류로는 확인하지 않았다.

### 발생 빈도 (2026-12-16 ~ 2026-12-18, CUBRID/cubrid PR의 gha-ci shell)

각 실행이 PR에 합친 develop 커밋에 CBRD-29147(`a875107fdf`)이 들어 있는지로 나누었다.

| develop 커밋 | 통과 | 실패 |
| --- | --- | --- |
| CBRD-29147 포함 | 17 | 6 |
| CBRD-29147 미포함 | 252 | 0 |

- CBRD-29147은 2026-12-18 16:03 (KST)에 develop에 머지되었다. 첫 실패는 같은 날 17:34 (KST)이다.
- 실패한 PR은 #9114, #9117, #9163, #9279, #9290, #9350이다. 변경 내용이 서로 관계없다.
- 실패한 실행의 예: https://github.com/CUBRID/cubrid/actions/runs/50251593868 , https://github.com/CUBRID/cubrid/actions/runs/50264714557

### ANALYSIS에서 확인할 것

- 5단계에서 `cubrid server start`가 어떤 오류로 실패하는가. 예를 들어 이전 서버가 아직 쥐고 있는 볼륨 잠금, `cub_pl`과의 충돌, `is_server_running ()`의 판단이 원인일 수 있다.
- 강제 종료된 서버가 완전히 끝나기 전에 `cubrid server start`가 불리면, 제품이 기다리거나 분명한 오류를 내야 하는가.
- 제품 동작이 맞다면, TC가 이전 `cub_server`와 `cub_pl`이 끝날 때까지 기다리게 고친다.
