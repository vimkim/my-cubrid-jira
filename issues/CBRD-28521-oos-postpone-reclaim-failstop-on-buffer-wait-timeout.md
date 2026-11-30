# [OOS] 커밋 postpone으로 실행하는 OOS 회수가 빈 버퍼 대기 시간 초과(-1123)를 만나면 여전히 서버를 FATAL로 종료한다

**한 줄 요약**: CBRD-28377(PR #8757)은 vacuum의 UPDATE 알림 회수 경로에서만 일시적 오류를 블록 재처리로 넘겼다. 커밋 postpone으로 실행하는 회수 경로(`oos_rv_reclaim_on_postpone ()`)는 같은 -1123에서 여전히 서버를 멈춘다. CBRD-28377의 Analysis 결정에서 후속 이슈로 넘긴 이 경로의 정책을 다룬다.

## Issue Triage

**이슈 수행 목적**: DELETE된 OOS 행을 vacuum이 REMOVE하거나 SA 모드에서 eager 삭제할 때, 빈 버퍼 프레임 대기 시간 초과 같은 일시적 오류만으로 서버가 FATAL로 종료되지 않게 한다. 회수가 끝나지 않은 chain은 새지 않아야 한다.

**이슈 수행 이유**: OOS 회수 의도(reclaim intent)를 커밋 postpone으로 실행하는 경로는 실패하면 서버를 멈추는 fail-stop 정책을 따른다(OOS-ADR-0008). 재시작 복구가 postpone을 다시 실행해 chain을 끝까지 지우게 하기 위해서다. 이 경로는 페이지 latch 대기를 무한으로 바꾸지만(`pgbuf_force_latch_wait ()`), 빈 버퍼 프레임 대기는 여전히 `page_latch_timeout_in_msecs`(기본 300초) 뒤 -1123(`ER_CSS_PTHREAD_COND_TIMEDOUT`)으로 끝나고, 이 오류는 fail-stop으로 간다. CBRD-28377은 vacuum 알림 경로만 고쳤다. postpone에는 실패를 넘길 "다음 실행"이 없어 같은 방식을 쓸 수 없기 때문이다.

**영향**: 버퍼가 고갈된 동안 OOS 테이블의 DELETE된 행을 vacuum이 정리하면(REMOVE), 서버가 `LOG FATAL ERROR` 로 종료되고 core를 남길 수 있다. 재시작 복구가 끝나야 서비스가 돌아오고, HA에서는 failover가 일어난다. 이 경로의 FATAL은 실제로 관찰하지 않았다. QA shell_long `bug_3627` 에서 관찰한 FATAL은 UPDATE 알림 경로였다(CBRD-28377). 같은 버퍼 고갈이 DELETE 부하와 겹치면 이 경로에서도 날 수 있다는 판단은 코드 근거이며, 발생 빈도는 알 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 현재 동작 (develop `26c69b7c69`, CBRD-28377 머지 후)

- `oos_rv_reclaim_on_postpone ()` 은 vacuum REMOVE system operation의 커밋과 SA 모드의 eager 삭제에서 커밋된 회수 의도를 실행한다. 실패하면 `oos_reclaim_fail_stop ()` → `logpb_fatal_error ()` 로 서버를 멈춘다.
- CBRD-28377은 `oos_reclaim_notified_chains ()` 에 일시적 오류 분류를 추가했다. 빈 버퍼 프레임·페이지 latch 대기 시간 초과(-1123, -1082, -836, -76, -72)와 메모리 부족(-3)이다. 이 오류들은 page fix나 private 복사 단계에서만 생기고, chunk 삭제를 로그에 남긴 뒤에는 생기지 않는다. 그래서 실패한 실행은 "tail 쪽 일부가 지워지고 head부터 연결된 prefix가 남은" 상태만 남기고, 회수기를 다시 실행하면 남은 prefix를 끝까지 지운다(OOS-ADR-0008 decision 3).
- 이 분류는 vacuum worker의 알림 경로에만 적용된다. postpone 경로는 -1123에서도 정지한다. 단위 시험 `OosReclaimTest.TimedOutWaitInTheReclaimOfACommittedIntentStillFailStops` 가 이 경계를 고정한다. 시험은 정지와 함께 남은 prefix가 유지되는 것도 확인한다.

### ANALYSIS에서 정할 것

- 이 경로에서 일시적 오류를 어떻게 다룰지 정한다. CBRD-28377의 Analysis에서 나온 후보는 같은 오류 분류로 그 자리에서 `oos_delete ()` 를 다시 시도하는 것이다. 분류가 같으므로 chain 안전성 근거도 같다.
- 그 자리 재시도의 비용: vacuum은 heap page write latch를 쥔 채로, eager 경로는 사용자 커밋 안에서 매번 최대 300초씩 다시 기다린다. 재시도 상한을 둘지, 상한 뒤에 정지할지 정해야 한다.
- OOS-ADR-0008은 fail-stop을 "first implementation"으로 승인했다. 동작을 바꾸면 ADR과 OOS-CONTEXT §4 개정이 필요하다.
- 버퍼 고갈의 원인 자체는 [CBRD-28378](https://jira.cubrid.org/browse/CBRD-28378)·[CBRD-28379](https://jira.cubrid.org/browse/CBRD-28379)에서 다룬다. 원인이 고쳐져도 버퍼 대기 시간 초과는 다른 부하에서 생길 수 있다.

### 다른 이슈와의 관계

- [CBRD-28377](https://jira.cubrid.org/browse/CBRD-28377): UPDATE 알림 경로의 같은 문제를 고쳤고, 이 경로를 후속으로 넘겼다(설명의 "Analysis 결정" 2).
- [CBRD-28276](https://jira.cubrid.org/browse/CBRD-28276): vacuum 재시도와 fail-stop의 운영 견고성(영구 오류의 무한 반복, 재시작 실패). 재시도 상한과 back-off를 정할 때 함께 본다.

## Expected Result

- 커밋 postpone 경로의 회수가 일시적 오류를 만나도 정한 정책에 따라 처리되고, 서버가 그것만으로 FATAL 종료되지 않는다. 회수가 끝나지 않은 chain이 새지 않는다.

## Actual Result

- -1123 등 일시적 오류에서 `LOG FATAL ERROR: oos_reclaim: committed reclaim failed with error -1123` 로 서버가 종료된다(코드 근거, 이 경로에서 관찰하지는 않음).

## Definition of done

- 정한 정책이 OOS-ADR-0008과 OOS-CONTEXT §4에 반영된다.
- 정책을 바꾼다면, fault injection으로 postpone 경로의 page fix에 -1123을 내는 시험에서 서버가 정한 대로 동작하고 chain이 모두 회수된다.
