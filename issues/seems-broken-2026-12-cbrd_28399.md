# [TC][seems-broken] cbrd_28399.sh: CBRD-28312 이후 서버 DML이 12400바이트 레코드 버퍼를 malloc하지 않아 시나리오 2~6과 8~12가 매번 NOK가 된다

`shell/_06_issues/_26_2h/cbrd_28399/cases/cbrd_28399.sh`

**한 줄 요약**: CBRD-28312(CUBRID/cubrid PR #9033)가 서버 DML의 레코드 버퍼를 스레드별 16KB 스크래치 버퍼로 바꾼 뒤, `cbrd_28399.sh`가 실패 주입 대상으로 삼는 12400바이트 malloc이 INSERT·UPDATE·REPLACE·ODKU·ALTER 경로에서 더 이상 일어나지 않아 이 TC가 그 엔진 변경을 포함한 모든 실행에서 실패한다. 이 이슈는 CBRD-28399 수정을 계속 검증할 수 있도록 TC의 실패 주입 방식을 고친다.

## Issue Triage

**이슈 수행 목적**: `cbrd_28399.sh`가 현재 develop 엔진에서 일관되게 통과하고, 서버가 DML의 레코드 버퍼를 할당하지 못할 때 문장이 "Out of virtual memory"로 끝나고 서버가 계속 동작하는지(CBRD-28399)를 다시 검증하게 한다.

**이슈 수행 이유**: 2026-12-08~2026-12-11 develop 대상 CI에서 CBRD-28312 커밋(`a8903508d3`, 2026-12-09 22:52 KST)을 포함한 엔진으로 돈 실행 107회가 모두 실패했고 통과는 0회다(서로 다른 PR 72개, develop 커밋 직접 실행 8회). 반대로 CBRD-28399 수정은 포함하고 CBRD-28312는 포함하지 않는 엔진으로 돈 실행 211회는 모두 통과했다. develop 커밋 단위로 봐도 `7cba3fe9e4`(CBRD-28312 직전)는 통과하고 `a8903508d3`부터 실패한다. 같은 엔진·TC 커밋에서 결과가 갈린 경우는 없다. 따라서 간헐 실패가 아니라 엔진 변경으로 TC의 전제가 깨진 결정적 실패다.

**영향**: develop 기반 PR의 `test_shell`이 이 TC 때문에 계속 실패하고, 재실행해도 다시 실패한다. PR 작성자와 리뷰어는 PR마다 이 실패가 자기 변경과 무관한지 직접 확인해야 하며, 같은 스위트의 새 실패가 이 실패에 묻힐 위험이 있다. 또 서버 DML 경로(시나리오 2~6, 8~12)에서 레코드 버퍼 할당 실패를 처리하는지는 현재 CI에서 검증되지 않는다. loaddb 경로(시나리오 1, 7)는 여전히 통과한다. 실패한 실행에서 서버 비정상 종료나 core는 없었다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC 동작

이 TC는 LD_PRELOAD shim(`failsize.c`)으로 cub_server의 malloc 중 지정한 크기 범위의 요청에 NULL을 돌려준다. INT와 12345바이트 VARCHAR로 된 행의 레코드 버퍼가 12400바이트(ALTER로 BIGINT가 되면 12404바이트)라는 점을 이용한다.

- 시나리오 1~6(대조군): 아무것도 거부하지 않고, 문장이 성공하면서 12400(12404)바이트 malloc이 shim 로그에 찍히는지 본다.
- 시나리오 7~12: 12400~12404바이트 요청을 거부하고, 문장이 "Out of virtual memory: unable to allocate 12400 memory bytes."로 실패하고 서버가 살아 있으며 테이블이 그대로인지 본다.
- 각 시나리오의 문장: loaddb -C, INSERT ... SELECT, UPDATE, REPLACE ... SELECT, INSERT ... ON DUPLICATE KEY UPDATE, ALTER TABLE ... MODIFY.

### 원인으로 보이는 엔진 변경

CBRD-28312(PR #9033, develop `a8903508d3`)는 서버 측 INSERT·UPDATE가 행마다 레코드 버퍼를 malloc하지 않도록, 스레드마다 `IO_MAX_PAGE_SIZE`(16KB) 크기의 스크래치 버퍼(`m_pending_record_scratch`)를 한 번 할당해 재사용하게 했다. `THREAD_ENTRY *`를 받는 `heap_pending_record` 생성자가 이 스크래치를 외부 버퍼로 붙이므로, 16KB보다 작은 12400바이트 레코드는 별도 malloc 없이 스크래치에 만들어진다. loaddb(`load_server_loader.cpp`)는 기본 생성자를 쓰므로 예전처럼 12400바이트를 할당하고, 그래서 시나리오 1과 7만 통과한다.

### 증상

판정 42개 중 20개가 NOK다. 시나리오 2~6은 첫 판정(12400/12404바이트 요청 관찰)만 NOK이고, 8~12는 shim 거부, 메모리 부족 오류, 테이블 상태 판정이 NOK다. 서버 응답·core 판정은 모두 OK다.

```text
cbrd_28399-4 : NOK
scenario 2 (ins): [1 row affected] and a request of 12400 bytes expected
--- out_c2.log
1 row affected. (0.002541 sec) Committed. (0.000006 sec)
--- shim_c2.log
failsize: malloc 28296
failsize: malloc 16384
failsize: malloc 16416
failsize: malloc 32816
failsize: malloc 19488
...
cbrd_28399-23 : NOK
scenario 8 (ins): the shim refused no request of 12400 bytes
cbrd_28399-24 : NOK
scenario 8 (ins): no out-of-memory error of 12400 bytes
--- out_r8.log
1 row affected. (0.001696 sec) Committed. (0.000004 sec)
cbrd_28399-26 : NOK
scenario 8: the table is not as expected: (SELECT COUNT (*) FROM r_ins) = 0
```

NOK 판정 번호(4, 7, 10, 13, 16, 23, 24, 26, 27, 28, 30, 31, 32, 34, 35, 36, 38, 39, 40, 42)는 확인한 실패 실행 3회에서 모두 같고, 실행한 러너 호스트는 서로 다르다. shim 로그의 16384바이트 요청이 스크래치 버퍼 할당으로 보인다.

### 발생 빈도 (2026-12-08 ~ 2026-12-11, develop 대상 CI)

- TC는 2026-12-08 13:51 KST(cubrid-testcases-private-ex PR #5533, 커밋 `829c0a923`)에 들어왔고, 엔진 수정 CBRD-28399(PR #9013, develop `5d89ad57b5`)는 1분 뒤 들어왔다. 이후 TC 변경은 없다.
- CBRD-28312(`a8903508d3`)를 포함한 엔진: 실패 107회, 통과 0회(서로 다른 PR 72개, develop 커밋 직접 실행 8회). 이와 별도로 로컬 이력에서 조상 관계를 확인하지 못한 develop 직접 실행 2회도 같은 증상으로 실패했다.
- CBRD-28399 수정은 포함하고 CBRD-28312는 포함하지 않는 엔진: 통과 211회, 실패 0회(develop 커밋 직접 실행 34회 포함).
- CBRD-28399 수정을 포함하지 않는 낡은 base의 PR 실행 9회도 실패했지만, 이 실패는 시나리오 7~12에서 서버가 SIGSEGV로 종료되는 수정 전 증상이라 이 이슈의 대상이 아니다.
- 같은 엔진 커밋·같은 TC 커밋에서 통과와 실패가 섞인 경우는 0건이다.

### 실패 예시

- <https://github.com/CUBRID/cubrid/actions/runs/48336699466> (develop 커밋 `a8903508d3` 직접 실행, shell shard 23, 2026-12-10)
- <https://github.com/CUBRID/cubrid/actions/runs/48513700992> (develop 직접 실행, shell shard 27, 2026-12-11)
- <https://github.com/CUBRID/cubrid/actions/runs/48547679316> (PR #9049, shell shard 46, 2026-12-11)
- 참고: PR #9033 자신의 CI(<https://github.com/CUBRID/cubrid/actions/runs/48048225657>, 2026-12-09)에서도 시나리오 2~6이 같은 이유로 NOK였다. 이 실행의 base에는 CBRD-28399 수정이 없어 시나리오 7의 core까지 함께 나왔고, 다른 낡은 base PR의 실패와 같이 분류되어 머지 전에 구분되지 않았다.

### ANALYSIS 확인 사항

- TC가 DML 경로의 레코드 버퍼 할당 실패를 다시 만들 방법. 후보로는 행을 16KB 스크래치보다 크게 만들어 스크래치 확장 할당을 거부하는 방법, 서버 시작 직후 스크래치 할당(16384바이트) 자체를 거부해 힙 버퍼 경로로 보내는 방법이 있다. 16384바이트 요청은 다른 할당에서도 나오므로 shim 범위만으로 구분되는지 확인해야 한다(후보이며 결정은 ANALYSIS에서 한다).
- 스크래치를 쓰는 지금의 DML 경로에서, 레코드가 스크래치보다 커서 `STANDARD_BLOCK_ALLOCATOR`로 확장할 때 할당 실패가 CBRD-28399 수정대로 `ER_OUT_OF_VIRTUAL_MEMORY`로 끝나는지. 스크래치 할당이 실패해 힙 버퍼 경로로 넘어갈 때도 같은지.
- TC 설명(DESCRIPTION)의 "A row of an INT and a 12345-byte VARCHAR has a record buffer of 12400 bytes" 전제를 loaddb와 서버 DML 경로로 나눠 고쳐 쓸지.
- 수정 전까지 CI에서 이 TC를 어떻게 다룰지(제외 또는 유지).

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈).
- CBRD-28399: 이 TC가 검증하는 레코드 버퍼 할당 실패 처리(Closed). 수정은 PR #9013으로 develop에 들어갔다.
- CBRD-28312: 서버 DML의 레코드 버퍼를 스레드별 스크래치로 바꾼 변경(Resolved, PR #9033). 이 변경 이후 실패가 시작됐다.
- 같은 실패를 다루는 다른 이슈는 찾지 못했다(cbrd_28399, failsize, CBRD-28399, seems-broken으로 검색).
