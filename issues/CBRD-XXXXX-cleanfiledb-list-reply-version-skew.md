# [cleanfiledb] CBRD-29094 이후 클라이언트가 이전 서버에 붙으면 파일 목록 조회가 초기화되지 않은 에러 코드로 실패할 수 있다

**한 줄 요약**: PR [#9305](https://github.com/CUBRID/cubrid/pull/9305) (CBRD-29094) 리뷰에서 찾은 호환성 문제다. 이 PR 은 `cleanfiledb` 가 파일 목록 조회의 결과 코드를 검사하게 한다. 그런데 이전 버전 서버는 결과 코드를 보내지 않으므로, 새 클라이언트는 초기화되지 않은 값을 읽는다.

## Issue Triage

**이슈 수행 목적**: 버전이 다른 클라이언트와 서버가 함께 쓰일 수 있다면, 새 `cleanfiledb` 가 이전 서버에서도 결정적으로 동작하게 한다. 그런 조합을 지원하지 않는다면 그 사실을 확인하고 이슈를 닫는다.

**이슈 수행 이유**:

- 클라이언트 `file_dump_file_list` 는 응답 버퍼로 `OR_INT_SIZE` 를 넘긴다. `net_client_request_recv_stream` 은 파일 크기 4바이트와 그 뒤 4바이트, 모두 8바이트 응답을 기대한다(`network_interface_cl.c:13122-13143`, `network_cl.c:3555-3563`).
- PR #9305 이전의 서버(`sfile_tracker_dump_file_list`)는 파일 크기 4바이트만 보낸다. 그러면 `COMPARE_SIZE_AND_BUFFER` 가 `ER_NET_DATASIZE_MISMATCH` 를 설정하고, 에러 코드 자리는 복사되지 않는다.
- 이 오류는 뒤이은 파일 수신이 `error` 를 덮어써서 호출자에게 전달되지 않는다. 그래서 `file_dump_file_list` 는 초기화되지 않은 `reply` 에서 에러 코드를 읽는다.
- PR #9305 이전에는 `cleanfiledb` 가 이 반환값을 버렸으므로 드러나지 않았다. PR #9305 부터는 반환값이 0 이 아니면 `cleanfiledb` 가 실패로 끝난다.

**영향**: PR #9305 이후의 `cleanfiledb` 가 그 이전 버전의 서버에 접속하면, 목록 조회가 무작위로 실패하거나 성공할 수 있다. 같은 버전끼리는 영향이 없다. 버전이 다른 조합이 실제로 허용되는지는 확인하지 않았다(소스 분석, 미실행).

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 아래 Sub-task 다. PR #9305 의 3차 self-review 에서 보고되었다(N1). 라인은 develop `3d41155f12` 에 PR #9305 를 적용한 상태 기준이다.

### 확인할 점

- 클라이언트와 서버의 버전이 다를 때 접속을 허용하는 규칙(`rel_get_net_compatible`, `check_client_capabilities`, `network_interface_sr.cpp:681-682`)에서, PR #9305 이전과 이후의 패치 버전 조합이 허용되는지 확인한다.
- 허용된다면 처리 후보는 다음과 같다(ANALYSIS 에서 확정).
  - 클라이언트가 실제로 받은 응답 크기를 보고, 에러 코드가 없으면 성공으로 본다.
  - `net_client_request_recv_stream` 이 크기 불일치 오류를 호출자에게 돌려주게 한다.
- 새 서버와 이전 클라이언트의 조합은 문제가 없다. 이전 클라이언트도 8바이트를 기대하고, 반환값을 버리기 때문이다.
- 재현 방법(제안, 미실행): PR #9305 이전 서버를 띄우고, PR #9305 이후의 `cubrid cleanfiledb` 로 목록을 조회한다. 종료 코드를 여러 번 확인한다.

### 관련 이슈

- [CBRD-29094](https://jira.cubrid.org/browse/CBRD-29094): 결과 코드 검사를 추가한 변경(PR #9305).

### Acceptance Criteria

- 버전이 다른 조합이 허용되는 경우, 새 `cleanfiledb` 가 이전 서버에서 목록을 정상으로 조회하고 종료 코드 0 으로 끝난다.
- 허용되지 않는 경우, 그 근거를 이슈에 기록하고 닫는다.
- 같은 버전 조합의 동작은 바뀌지 않는다.
