# [CDC] CDC 세션 takeover 시 이전 연결이 CLOSING으로 바뀌지 않아, 이전 연결의 CDC 요청이 extraction_timeout까지 대기한다

**한 줄 요약**: PR #8850(CBRD-28464) 코드 리뷰에서 찾은 기존 결함이다. 새 CDC 클라이언트가 세션을 넘겨받을 때 이전 연결의 close가 CLOSING 상태 변경에 도달하지 않는다. 그래서 이전 연결의 CDC 로그 추출 요청이 `extraction_timeout`까지 기다리고, 그동안 이전 연결의 close, fd, 클라이언트 슬롯이 해제되지 않는다. 이 이슈는 이 대기를 끝내는 처리를 다룬다.

## Issue Triage

**이슈 수행 목적**: CDC 세션 takeover 후 이전 연결의 CDC 요청이 곧바로 끝나고, 이전 연결이 지체 없이 닫히게 한다.

**이슈 수행 이유**: takeover는 비정상 종료한 CDC 클라이언트가 다시 접속할 때 쓰는 경로다. 이 경로에서 이전 연결의 close 요청은 "트랜잭션 인덱스 대기" 재시도 분기로만 가고, `CONN_OPEN -> CONN_CLOSING` 변경에 도달하지 않는다(소스 확인, 실행 재현 없음). PR #8850은 CDC 대기 루프에 "연결이 OPEN이 아니면 중단" 조건을 추가했지만, 이 경로에서는 그 조건이 성립하지 않는다. PR #8850 본문의 Remarks도 이 경로를 범위 밖으로 둔다.

**영향**: takeover가 일어날 때마다 이전 연결의 close, 소켓 fd, 클라이언트 슬롯이 최대 `extraction_timeout` 동안 남는다. libcubridlog는 이 값을 클라이언트 쪽에서 0~360초로 제한하지만 서버는 범위를 검사하지 않는다. 그동안 이전 요청이 공유 CDC 큐의 항목을 소비할 수 있는지는 확인되지 않았다(ANALYSIS 질문 참고). 발생 빈도와 운영 영향의 크기는 측정하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 배경

- CDC(Change Data Capture) 클라이언트(libcubridlog)는 서버의 CDC 세션을 하나만 소유한다. 소유자는 `cdc_Session_owner`에 fd와 client_id로 기록된다(CBRD-27436).
- 이전 CDC 클라이언트가 세션을 끝내지 못하고 죽은 뒤(예: Ctrl+C) 새 클라이언트가 접속하면, `scdc_start_session`이 세션을 넘겨받는다(takeover). 그 뒤 이전 연결에 shutdown을 요청하고 기다리지 않는다.
- CDC 연결에는 트랜잭션이 없다. 그래서 연결이 닫혀도 실행 중인 CDC 요청은 인터럽트되지 않는다. 로그 추출 요청(`cdc_make_loginfo`)은 큐가 비어 있으면 1초씩 자면서 `extraction_timeout`까지 기다린다.

### 소스 경로

줄 번호는 PR #8850 head `647a0db69ea0202d9bfd8110df5202081cffa589` 기준이다. `network_interface_sr.cpp`와 `connection_worker.cpp`의 해당 줄은 base `26c69b7c6962fc56f69a7273a6b2fb225e1a030e`와 `origin/develop` `fc874e82ad819596628c9503d260dfd7b7b0756a`에서도 같다. `log_manager.c`는 develop에서 줄 번호가 다르며, 아래에 따로 적는다.

1. `scdc_start_session`이 takeover로 세션을 차지한다(`network_interface_sr.cpp:13307`, `log_extract_owner_claim (..., true, ...)`). 이전 연결이 아직 OPEN이면 대기 없이 shutdown을 요청한다(`network_interface_sr.cpp:13329`, `css_request_shutdown_conn (prev_conn, 0, false, 0)`).
2. 연결 worker의 `handle_connection_close`(`connection_worker.cpp:944`)는 다음 조건이 모두 참이면 `stop_talk`만 세우고 1ms 뒤 다시 시도한다(`connection_worker.cpp:965-978`).
   - `requires_client_info (ctx)`: 이전 연결의 fd가 더는 `cdc_Session_owner.fd`가 아니므로 참이다(`connection_worker.cpp:845-856`). 소유자 fd는 이미 새 연결의 fd다.
   - `get_tran_index () == NULL_TRAN_INDEX`: CDC 연결에는 트랜잭션이 없으므로 참이다.
   - `is_registering_client (ctx)`: 이전 연결의 CDC 요청이 실행 중이라 working task 수가 1이므로 참이다(`connection_worker.cpp:858-861`).
3. 따라서 `CONN_OPEN -> CONN_CLOSING` 변경(`connection_worker.cpp:985-991`)에 도달하지 않는다. 재시도는 이전 요청이 끝나 working task 수가 0이 될 때까지 반복된다.
4. 이전 요청은 `cdc_make_loginfo`의 대기 루프에 있다. PR #8850이 추가한 `conn_entry->status != CONN_OPEN` 검사(`log_manager.c:16687-16691`, head)는 상태가 계속 OPEN이라 성립하지 않는다. 루프는 큐에 항목이 생기거나 `extraction_timeout`이 지날 때 끝난다(`log_manager.c:16679-16704`, head; develop에는 이 검사가 아직 없고 대기 루프는 `log_manager.c:16741-16755` 부근).
5. `extraction_timeout`은 클라이언트 요청에서 읽고(`network_interface_sr.cpp:13200`) 범위 검사 없이 전역 값으로 저장된다(`cdc_set_configuration`, `log_manager.c:17010` head, `17060` develop). 대기 루프는 매 반복 이 전역 값을 읽으므로, takeover 뒤에는 새 세션이 보낸 값이 이전 요청의 대기 상한이 된다(소스 해석). libcubridlog는 0~360초만 허용하지만(`cubrid_log.c:190-202`), 라이브러리를 쓰지 않는 클라이언트는 임의의 int를 보낼 수 있다.

### PR #8850 전후

- base(develop)에서도 2-3단계는 같다. CDC 요청이 실행 중인 동안 working task 수가 1이고, 같은 재시도 분기를 탄다. 이 결함은 PR #8850이 만든 것이 아니다.
- PR #8850은 CDC 요청이 끝날 때까지 연결을 유지하고, CLOSING이면 대기를 끝내게 한다. 이 경로는 CLOSING이 되지 않으므로 이전 연결이 `extraction_timeout`까지 남는 동작은 그대로다. PR #8850 Remarks: "CDC 세션을 다른 연결이 넘겨받는 경로는 CLOSING이 아니라 기존 extraction_timeout까지 기다린다".

### 관련 위험 (미확인, 소스 해석만)

takeover 시점에 이전 소유자의 요청이 `cdc_make_loginfo` 끝의 `while (cdc_Gl.consumer.consumed_queue_size != 0) cdc_wakeup_producer ();` 루프(`log_manager.c:16781-16784`, head; develop `16831` 부근)에 있을 수 있다. 이 루프에는 sleep이 없다. `cdc_wakeup_producer`는 `cdc_Gl.producer.request`를 `CDC_REQUEST_PRODUCER_NONE`으로 바꾼다(`log_manager.c:14988`, head). 새 소유자가 `cdc_pause_producer`로 설정한 `CDC_REQUEST_PRODUCER_TO_WAIT`(`log_manager.c:14973`)를 이 값이 덮어쓸 수 있다. `cdc_pause_producer`는 producer가 WAIT가 될 때까지 타임아웃이나 연결 검사 없이 1초씩 기다린다(`log_manager.c:14975-14978`). 그러면 새 세션의 시작이 producer가 다른 이유로 WAIT에 들어갈 때(예: 큐가 가득 찰 때)까지 늦어질 수 있다. 이 상호작용은 실행해 보지 않았다.

### 근거와 검증 수준

- 출처: PR #8850 코드 리뷰(https://github.com/CUBRID/cubrid/pull/8850, 리뷰 보고서 https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-28464/code-review-pr8850-647a0db/report.md 의 N-4, R-1).
- 검증 수준: 위 내용은 모두 소스를 읽고 내린 결론이다. 런타임 재현이나 테스트는 하지 않았다.

### 재현 방안 (제안, 미실행)

1. 디버그 빌드 서버에 libcubridlog 클라이언트 A로 CDC 세션을 열고, 변경이 없는 상태에서 `extraction_timeout`을 360초로 두고 로그 추출을 요청한다(큐가 빈 대기 상태).
2. 다른 클라이언트 B로 같은 DB에 CDC 세션을 시작해 takeover를 일으킨다.
3. 서버 연결 로그에서 A 연결에 `retry for transaction index`가 반복되는지, A 연결의 status가 OPEN으로 남는지 확인한다. A의 요청이 끝나고 A 연결이 해제될 때까지의 시간을 잰다.
4. 관련 위험 확인: A가 `log_manager.c:16781` 루프에 있을 때 B가 세션을 시작하게 하고(gdb 중단점), `cdc_Gl.producer.request` 값과 B의 `cdc_pause_producer` 대기 시간을 관찰한다.

### Expected Result

takeover 후 이전 연결의 CDC 요청이 곧 끝나고, 이전 연결이 닫혀 fd와 클라이언트 슬롯이 해제된다(CBRD-26911의 기대 결과: 기존 연결은 강제로 정리된다).

### Actual Result (소스 해석)

이전 연결은 OPEN으로 남고 close는 1ms마다 재시도된다. 이전 요청은 큐 항목이 생기거나 `extraction_timeout`이 지날 때까지 기다린다.

### ANALYSIS에서 확인할 질문

- 대기 중이던 이전 요청이 takeover 뒤 새 세션용으로 생성된 큐 항목을 소비하고 공유 상태(`cdc_Gl.consumer.next_lsa`, `log_info`)를 바꿀 수 있는가? 그렇다면 새 세션의 로그 추출 결과에 영향이 있는가? 이전 요청은 진입 시점에만 소유자를 확인한다(`network_interface_sr.cpp:13495`).
- takeover 경로에서 이전 연결의 close가 `requires_client_info` 분기를 타지 않게 할지, 이전 요청이 소유권을 잃은 것을 대기 루프에서 감지하게 할지 등 해결 방향.
- 서버에서 `extraction_timeout` 범위를 검사해야 하는가?
- 위 관련 위험(`producer.request` 덮어쓰기)이 실제로 발생하는가? 이 이슈에서 함께 다룰지, 분리할지.

### 관련 이슈

- CBRD-28464 (PR #8850): CDC 요청이 끝날 때까지 연결을 유지하는 변경. 이 이슈는 그 변경이 범위 밖으로 둔 takeover 경로다.
- CBRD-27436: CDC 세션 소유자(`cdc_Session_owner`) 도입. 소유 연결이 아니면 `requires_client_info`가 참이 되는 조건이 이 변경과 함께 들어왔다.
- CBRD-26911: 비정상 종료한 CDC 클라이언트가 다시 접속할 수 있도록 takeover를 도입한 이슈다. 이 이슈의 기대 결과는 "기존 연결(소켓)은 강제로 정리된다"이다. 지금 동작은 이 정리를 `extraction_timeout`만큼 늦춘다.
- CBRD-28515: 재접속 직후 producer가 깨우기를 잃는 경합(cond_wait 진입 전의 signal 유실). 위 "관련 위험"과 같은 producer 멈춤·깨우기 코드를 다루지만 원인이 다르다. 이 이슈의 위험은 이전 소유자의 `cdc_wakeup_producer`가 새 소유자의 `TO_WAIT` 요청을 덮어쓰는 것이다.

### 분류 제안

- JIRA 유형: Correct Error (Reliability / recovery, 연결 자원 해제 지연)
- Affects Version/s: guava (develop에서 소스로 확인. 릴리스 버전은 확인하지 않음)
- 컴포넌트: CDC, 서버 연결 관리 (`connection_worker`, `network_interface_sr`, `log_manager`)
