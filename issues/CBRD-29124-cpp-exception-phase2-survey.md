# [2차] storage 밖 서버 모듈의 C++ 예외 경계를 전수조사하고 모듈별 Sub-task 로 나눈다

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 2차 단계 조사 Sub-task 다. 1차 `src/storage` 조사와 같은 기준으로 서버 쪽 나머지 모듈을 조사한다. 그 결과로 모듈별 정비 Sub-task 를 만든다.

## Issue Triage

**이슈 수행 목적**: storage 밖 서버 모듈에서 예외가 C 에러코드 경계를 넘을 수 있는 지점을 위험도별 목록으로 만든다. 이 목록을 정비 Sub-task 로 나눈다.

**이슈 수행 이유**: 1차 조사는 `src/storage` 만 다뤘다. 서버 코드 대부분은 storage 밖에 있다. storage 밖에서도 STL 컨테이너와 `new` 를 쓰고, 각자 try/catch 를 쓴다. 서버에는 빠져나온 예외를 받는 상위 처리가 없으므로(CBRD-29093), 모듈마다 같은 조사가 필요하다.

**영향**: 조사하지 않은 모듈에 남은 지점은 메모리 부족 시 서버 abort 나 래치/락 누수로 이어질 수 있다. 이 Sub-task 자체는 조사이며 제품 동작을 바꾸지 않는다.

**이슈 수행 방안**: 1차 조사 방법을 따른다. 리포트는 my-cubrid-docs 의 `code-analysis/cpp-exception/storage-audit.md` 다. 위험 등급 기준도 1차와 같다(R1 자원 보유, R2 C 경계, R3 국소 처리, R4 논리 예외).

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 진행 단계 3 에 해당한다.

### 조사 범위 (안)

- `src/transaction`, `src/query` (`parallel` 포함), `src/optimizer`, `src/object`, `src/communication`, `src/connection`, `src/sp`, `src/thread`, `src/base`, `src/session`, `src/loaddb`
- 위 모듈 중 서버(SERVER_MODE, SA_MODE)로 빌드되는 코드를 먼저 본다. client 전용 코드는 우선순위를 낮춘다.
- 1차 조사에서 미룬 항목도 포함한다.
  - `multi_index_unique_stats` 호출자(`locator_sr.c`, `query_executor.c`, `log_tran_table.c`)가 무엇을 쥐고 있는지
  - `entry::pair_oos_oids` 의 locator 호출자(`locator_sr.c:7825, 18526, 18880`)

### 산출물

- 모듈별 위험도 분류표와 근거 파일. 형식은 1차 리포트와 같다.
- 모듈별 정비 Sub-task 초안
- 진단용 terminate 핸들러(`std::set_terminate` 로 예외 타입을 server error log 에 남김)를 도입할지에 대한 권고

### Acceptance Criteria

- 조사 범위의 모든 모듈에 대해 R1/R2 목록이 나오고, 각 항목에 근거 위치가 있다.
- R1/R2 를 처리할 Sub-task 가 Epic 아래에 만들어진다.
