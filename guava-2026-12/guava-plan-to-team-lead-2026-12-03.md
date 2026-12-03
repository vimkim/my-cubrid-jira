# guava 이슈 처리 계획 (김대현, 2026-12-03)

## 요약

- 대상: 제 담당 미해결 guava 이슈 40건 (Planned Version 또는 Affects Version이 guava)
- **반납 13건**: 12/18(금)까지 RESOLVED가 어려워 팀장님께 돌려드립니다. 모두 재할당을 마쳤습니다.
- **유지 27건**: 제가 처리합니다. OOS 이슈는 12/02에 공유드린 OOS 완료 일정을 따릅니다.
  - 12/18까지 처리: 23건
  - 12/31 목표: 4건(OOS 성능 항목). OOS 완료 일정에서 연내 마감으로 잡았던 항목입니다.
- 판단 기준: 12/18까지 수정, 리뷰, 머지, RESOLVED를 모두 끝낼 수 있는지 봤습니다. OOS 이슈는 이미 공유드린 OOS 완료 일정을 따랐습니다.
- 별도: flaky EPIC(CBRD-28582) 서브태스크 7건도 팀장님께 재할당했습니다(guava 아님, 아래 참고).

## 1. 반납 (13건)

### 1-1. 이번 주에 등록한 결함, PR 없음 (7건, 재할당 완료)

7건 모두 다른 PR을 리뷰하다가 찾은 develop의 기존 결함입니다. 원인 분석과 코드 위치는 각 JIRA 본문에 적어 두었습니다.

| 번호 | 제목 | 내용 | 되돌린 이유 |
|---|---|---|---|
| [CBRD-28601](https://jira.cubrid.org/browse/CBRD-28601) | compactdb_page_reclaim_only가 1·2면 compactdb -S가 SIGSEGV로 끝난다 | 파라미터가 1이나 2면 `compactdb_start`가 스레드 엔트리를 얻기 전에 pass 2·3으로 건너뛰어, `catalog_reclaim_space(NULL)`에서 SIGSEGV가 납니다. 원인 위치(`compactdb.c:227-234`)까지 확인했습니다. | PR 없음. 원래 있던 결함이라 guava 기능과 관계없습니다. 12/18까지 수정, 리뷰, 머지를 마치기 어렵습니다. |
| [CBRD-28600](https://jira.cubrid.org/browse/CBRD-28600) | [compactdb] 컬럼 도메인으로 쓰이던 테이블을 DROP한 뒤 compactdb -S를 실행하면 debug 빌드가 catalog_class.c:3375 assertion으로 종료된다 | compactdb가 `_db_domain` 행을 1-byte 오프셋 형식으로 다시 쓰는데, 카탈로그 읽기 함수는 2·4-byte만 허용하는 assert를 둡니다. | PR 없음. 형식 약속을 어느 쪽에 맞출지 설계 판단이 먼저 필요합니다. debug 빌드에서만 생깁니다. |
| [CBRD-28599](https://jira.cubrid.org/browse/CBRD-28599) | compactdb -S가 SHARED·CLASS ATTRIBUTE에 남은 삭제된 객체 참조를 정리하지 않는다 | compactdb가 클래스 객체의 SHARED·CLASS ATTRIBUTE 값을 처리하지 않아, 회수된 OID에 새로 INSERT한 행을 그 값이 가리키게 됩니다. | PR 없음. 클래스 객체 갱신 경로를 새로 다뤄야 해서 수정과 검증 범위가 큽니다. |
| [CBRD-28570](https://jira.cubrid.org/browse/CBRD-28570) | [CDC] CDC 세션 takeover 시 이전 연결이 CLOSING으로 바뀌지 않아, 이전 연결의 CDC 요청이 extraction_timeout까지 대기한다 | CDC 세션을 넘겨받을 때 이전 연결이 CLOSING으로 바뀌지 않아, 이전 요청이 `extraction_timeout`까지 대기하며 fd와 슬롯을 잡고 있습니다. | PR 없음. 연결 생명주기를 바꾸는 작업이라 리뷰 부담이 큽니다. 대기는 timeout 뒤에 풀립니다. |
| [CBRD-28571](https://jira.cubrid.org/browse/CBRD-28571) | pgbuf_simple_fix가 남긴 trylock 오류로 이후 페이지 fix가 실패할 수 있다 | `pgbuf_simple_fix()`가 trylock 실패 오류를 지우지 않아, 같은 스레드의 관계없는 `pgbuf_fix()`가 이 오류 때문에 실패할 수 있습니다. | PR 없음. 12/18까지 수정, 리뷰, 머지를 마치기 어렵습니다. |
| [CBRD-28572](https://jira.cubrid.org/browse/CBRD-28572) | 기동 실패 정리 중 HA delay 데몬이 지운 page flush 데몬을 깨워 크래시할 수 있다 | 기동 실패 정리 경로가 HA delay 데몬을 멈추기 전에 page buffer 데몬을 지웁니다. | PR 없음. 재현 테스트를 만드는 데 시간이 걸립니다. |
| [CBRD-28573](https://jira.cubrid.org/browse/CBRD-28573) | [PGBUF] ordered fix가 재정렬 중 놓은 보유 페이지의 dealloc 보호를 등록한 BCB가 아닌 현재 BCB에서 해제한다 | ordered fix가 등록한 dealloc 보호를, 등록한 BCB가 아니라 해제 시점에 페이지를 가진 BCB에서 풉니다. | PR 없음. 동시성 경로라서 수정과 검증 부담이 큽니다. |

### 1-2. 분석 단계 이슈 (5건, 재할당 완료)

| 번호 | 제목 | 내용 | 되돌린 이유 |
|---|---|---|---|
| [CBRD-27443](https://jira.cubrid.org/browse/CBRD-27443) | 백그라운드 서버가 호출자의 파일 디스크립터를 유지해 후속 명령의 잠금 획득을 막음 | 서버나 관리 프로세스가 호출자의 출력 fd를 계속 열어 둬서 `cubrid server start \| cat` 같은 호출이 끝나지 않습니다. | Draft PR #8094가 10월부터 멈춰 있고 CI가 실패합니다. 서비스 생명주기 전반을 건드려 마무리 부담이 큽니다. |
| [CBRD-26325](https://jira.cubrid.org/browse/CBRD-26325) | [Regression] Core dumped in pgbuf_timed_sleep at src/storage/page_buffer.c:6850 | QA 회귀 테스트(11.5.0.1962 debug)에서 `pgbuf_timed_sleep` core가 났습니다. | 재현 조건을 확보하지 못했습니다. 2주 안에 원인 확정과 수정까지 가기 어렵습니다. |
| [CBRD-27625](https://jira.cubrid.org/browse/CBRD-27625) | skip dwb when temp write | `addvoldb -p temp`가 볼륨 전체를 다시 쓸 때 DWB를 거쳐 두 번 씁니다(1G 볼륨에 8.40초). | 성능 개선이라 guava 필수 항목이 아닙니다. 측정까지만 했고 PR이 없습니다. |
| [CBRD-27626](https://jira.cubrid.org/browse/CBRD-27626) | no fsync on temp | 복구에 쓰이지 않는 임시 볼륨을 여러 경로에서 fsync합니다(인덱스 생성에서 fdatasync 1,624회, 3.99초). | 성능 개선입니다. 동기화 경로 여러 곳을 바꿔야 하고 PR이 없습니다. |
| [CBRD-27627](https://jira.cubrid.org/browse/CBRD-27627) | btree sort workers write-through the sort run | 정렬 run 페이지가 dirty로 남아 flush 데몬 하나를 기다립니다. 정렬 워커가 직접 write-through하게 합니다. | 성능 개선이고 CBRD-27626이 먼저 끝나야 합니다. PR이 없습니다. |

### 1-3. 기타, 장기 정체 (1건, 재할당 완료)

| 번호 | 제목 | 내용 | 되돌린 이유 |
|---|---|---|---|
| [CBRD-27712](https://jira.cubrid.org/browse/CBRD-27712) | 3rdparty 분리 빌드 및 경로 지정 재사용 지원 | 한 번 빌드한 3rdparty를 재사용해 GHA 빌드 시간과 사내 IDC 외부 네트워크 사용을 줄입니다. | Draft PR #8227이 10/22부터 멈춰 있습니다. 빌드 체계를 바꾸는 작업이라 검증 범위가 큽니다. |

## 참고: flaky EPIC 서브태스크 (guava 아님, 7건)

2026년 12월 develop strict flaky 모음(CBRD-28582) 아래에서 제 담당이던 서브태스크 7건을 팀장님께 재할당했습니다.

| 번호 | 제목 |
|---|---|
| [CBRD-28586](https://jira.cubrid.org/browse/CBRD-28586) | [TC][flaky] bug_bts_7452.sh: CBRD-27581 이후 checkdb를 SIGINT로 중단하면 서버 로그에 인덱스 OID 개수 불일치 Internal error가 남는다 |
| [CBRD-28588](https://jira.cubrid.org/browse/CBRD-28588) | [TC][flaky] cbrd_21737.sh: statdump를 종료한 직후 확인한 stat.log가 비어 있다 |
| [CBRD-28589](https://jira.cubrid.org/browse/CBRD-28589) | [TC][flaky] cbrd_23768.sh: PID 부분 문자열 grep이 다른 프로세스와 맞아 Test 1.2가 잠금 경합으로 오판한다 |
| [CBRD-28593](https://jira.cubrid.org/browse/CBRD-28593) | [TC][flaky] cbrd_27099.sh: 원격 DML이 페이지 래치 대기 시간 초과로 실패해 커밋 직후 가시성 검사가 NOK가 된다 |
| [CBRD-28595](https://jira.cubrid.org/browse/CBRD-28595) | [TC][flaky] cbrd_28061.sh: fault_injection_ids를 끈 직후 vacuum 스레드가 sysprm_find_fi_code_in_integer_list에서 core를 남긴다 |
| [CBRD-28596](https://jira.cubrid.org/browse/CBRD-28596) | [TC][flaky] cbrd_28307.sh: 첫 라운드에서 CDC 클라이언트가 4초 동안 로그 항목을 하나도 추출하지 못한다 |
| [CBRD-28597](https://jira.cubrid.org/browse/CBRD-28597) | [TC][flaky] code_coverage/2.sh: 고정 sleep 뒤 두 번째 세션 csql이 아직 남아 있어 잠금 시나리오 하나가 Failed가 된다 |

## 2. 유지 (27건)

### 2-1. PR이 있는 이슈 (11건)

| 번호 | 제목 | 내용 | 유지 이유 | RESOLVED까지 남은 단계 | 목표일 |
|---|---|---|---|---|---|
| [CBRD-28268](https://jira.cubrid.org/browse/CBRD-28268) | [OOS] createdb -r에서 oos_trigger_threshold가 허용 범위를 벗어나면 기존 DB를 지운 뒤 생성에 실패하고 databases.txt 항목만 남는다 | `createdb -r`가 기존 볼륨을 지운 뒤에 threshold 범위를 검사해, 실패하면 열 수 없는 `databases.txt` 항목만 남습니다. | 수정이 이미 develop에 머지됐습니다. | PR #8849 머지 완료. Resolve 전환만 남았습니다. | 12/03 |
| [CBRD-28065](https://jira.cubrid.org/browse/CBRD-28065) | [Log] COMMIT 성공을 받은 트랜잭션이 직후 서버 강제 종료 뒤 재시작 복구에서 롤백된다 | 커밋 로그 레코드가 디스크에 쓰이기 전에 커밋 대기가 끝나, 강제 종료 뒤 복구에서 커밋된 트랜잭션이 롤백됩니다. | develop 수정은 머지됐고 백포트도 모두 승인을 받았습니다. | 백포트 3건(#8643, #8644, #8645) 머지가 남았습니다. | 12/04 |
| [CBRD-28378](https://jira.cubrid.org/browse/CBRD-28378) | [OOS] 동시 OOS INSERT가 할당 직후의 빈 OOS 페이지를 서로 노리다 버퍼 프레임이 LRU 밖에 버려져, 버퍼가 고갈되고 INSERT가 300초씩 멈춘다 (shell_long bug_3627) | 동시 OOS INSERT가 할당 직후의 빈 페이지를 서로 노리다 버퍼 프레임이 LRU 밖에 버려져, 버퍼가 고갈되고 INSERT가 300초씩 멈춥니다. | PR이 승인을 받았습니다. | PR #8754: CI 정리와 머지가 남았습니다. | 12/04 |
| [CBRD-28281](https://jira.cubrid.org/browse/CBRD-28281) | [OOS] 빈 OOS 페이지를 반환하지 않고 제자리에서 재사용 (ADR-0011) | 빈 OOS 페이지를 파일 관리자에 반환하지 않고 제자리에서 다시 쓰며, vacuum fast path를 없앱니다. | PR이 승인을 받았습니다. | PR #8493: CI 정리와 머지가 남았습니다. | 12/04 |
| [CBRD-27924](https://jira.cubrid.org/browse/CBRD-27924) | [OOS] SA compact의 representation 재작성에 OOS 배치 정책 적용 | SA compact가 행을 재작성할 때 일반 UPDATE·CS compact와 같은 OOS 배치 정책을 적용합니다. | PR이 승인을 받았습니다. | PR #8845: CI 정리와 머지가 남았습니다. | 12/04 |
| [CBRD-28051](https://jira.cubrid.org/browse/CBRD-28051) | [OOS] 고정 길이 부분만으로 한 페이지를 넘는 테이블을 DDL 시점에 거부 | 고정 길이 컬럼만으로 한 페이지를 넘는 테이블을 DDL 시점에 거부해, DDL은 성공하는데 모든 쓰기가 실패하는 상황을 막습니다. | PR이 승인을 받았습니다. | PR #8844: CI 정리와 머지가 남았습니다. | 12/04 |
| [CBRD-28017](https://jira.cubrid.org/browse/CBRD-28017) | [OOS] OOS 페이지 탐색이 헤더 페이지 접근 실패와 인터럽트를 버리고 새 페이지 할당으로 넘어간다 | `oos_find_best_page`가 헤더 접근 실패를 확인하지 않고 새 페이지 할당으로 넘어가 `ER_INTERRUPTED`까지 무시합니다. | OOS 결함이고 PR이 있습니다. 수정 범위가 좁습니다. | Draft PR #8837: CI 정리, 리뷰, 머지가 남았습니다. | 12/04 |
| [CBRD-28550](https://jira.cubrid.org/browse/CBRD-28550) | [OOS] 클라이언트 객체 fetch에서 copy area보다 큰 OOS 레코드의 chunk를 두 번 읽는 문제 | copy area보다 큰 OOS 레코드를 fetch하면, 크기를 판단하기 전에 chunk를 다 읽어서 재시도 때 같은 chunk를 다시 읽습니다. | 원인을 확인했고 PR이 있습니다. 수정 범위가 좁습니다. | Draft PR #8889: CI 정리, 리뷰, 머지가 남았습니다. | 12/11 |
| [CBRD-28578](https://jira.cubrid.org/browse/CBRD-28578) | [OOS] OOS 값을 INSERT하다가 새 OOS 파일 페이지를 할당할 때 cub_server가 pgbuf_fix NEW_PAGE assertion으로 비정상 종료한다 | 삭제된 파일의 오래된 bestspace hint 때문에, 새로 할당한 OOS 페이지에 이전 내용이 버퍼에 남아 assertion이 납니다. | 원인을 확인했고 PR이 있습니다. 수정 범위가 좁습니다. | Draft PR #8903: CI 정리, 리뷰, 머지가 남았습니다. | 12/18 |
| [CBRD-28296](https://jira.cubrid.org/browse/CBRD-28296) | [TC] shell bug_bts_13242의 lock dump가 SELECT 완료 전에 실행되어 간헐 실패한다 | 잠금 획득이 끝나기 전에 `lockdb`를 실행해 간헐적으로 NOK가 납니다. OOS TC에서 만든 동기화 수정을 develop TC로 옮깁니다. | TC만 고치는 작은 수정이고 PR이 있습니다. | Draft PR #8896: 리뷰와 머지가 남았습니다. | 12/18 |
| [CBRD-27884](https://jira.cubrid.org/browse/CBRD-27884) | [OOS] heap 속성 쓰기 함수 두 곳에 복사된 LOB 복사 코드를 하나로 합친다 | 두 heap 속성 쓰기 함수에 복사된 LOB 복사 코드(약 40줄)를 한 함수로 합칩니다. 동작은 바뀌지 않습니다. | 동작이 바뀌지 않는 작은 정리 작업이고 PR이 있습니다. | Draft PR #8369: 필요한지 확인한 뒤 머지하거나 종결합니다. | 12/18 |

### 2-2. OOS 완료 일정에 따라 12/18까지 처리 (8건)

| 번호 | 제목 | 내용 | 유지 이유 | RESOLVED까지 남은 단계 | 목표일 |
|---|---|---|---|---|---|
| [CBRD-27872](https://jira.cubrid.org/browse/CBRD-27872) | [OOS] [M2] 재시작이나 삭제 뒤 새 OOS 페이지를 할당하는 INSERT가 파일 크기에 비례해 느려진다 | 재시작이나 삭제 뒤 첫 새 페이지 할당이 OOS 파일의 모든 데이터 페이지를 검사합니다(약 2만 페이지에서 0.23~0.25초). | OOS 완료 일정의 항목입니다. PR #8493(CBRD-28281)으로 해소될 것으로 봅니다. | #8493 머지 뒤 다시 측정해서 해소를 확인하고 종결합니다. | 12/09 |
| [CBRD-28273](https://jira.cubrid.org/browse/CBRD-28273) | [OOS] serial 행 keep-form의 OOS stub 유지 분기와 DDL 병합 분기를 자동 테스트로 검증한다 | serial 테스트가 keep-form의 OOS stub 유지 분기와 DDL 병합 분기를 실행하지 않아, 두 분기를 검증하는 자동 테스트를 만듭니다. | OOS 완료 일정의 검증 보강 항목입니다. | 테스트 작성, PR, 리뷰, 머지가 남았습니다. | 12/10 |
| [CBRD-27982](https://jira.cubrid.org/browse/CBRD-27982) | [OOS][VACUUM] 재사용된 heap 파일에서 DROP 전 MVCCID를 가진 UPDATE의 OOS 회수를 vacuum이 건너뛴다 | DROP된 테이블의 heap 파일을 재사용한 뒤 DROP 전 MVCCID를 가진 UPDATE가 버린 OOS chain을 vacuum이 회수하지 않습니다. | OOS 완료 일정의 정합성 결함 항목입니다. | 수정, PR, 리뷰, 머지가 남았습니다. | 12/11 |
| [CBRD-27981](https://jira.cubrid.org/browse/CBRD-27981) | [OOS] snapshot 없는 OOS reader가 tail-first 회수와 겹칠 수 있는지 조사한다 | MVCC snapshot 없이 OOS chain을 읽는 호출자가 회수 중인 chain과 겹칠 수 있는지 조사합니다. | OOS 완료 일정의 조사 항목입니다. | 조사 결론을 내고, 필요하면 보강 PR을 냅니다. | 12/11 |
| [CBRD-28022](https://jira.cubrid.org/browse/CBRD-28022) | [OOS] relocation 행 vacuum이 OOS 삭제가 끝날 때까지 힙 헤더 페이지를 쥐고 있어, 같은 테이블의 INSERT가 vacuum을 기다린다 | vacuum이 relocation 행의 home 페이지(힙 헤더 페이지)를 쥔 채 OOS를 삭제해, 같은 테이블의 INSERT가 기다립니다. | OOS 완료 일정의 결함 항목입니다. | 수정, PR, 리뷰, 머지가 남았습니다. | 12/18 |
| [CBRD-28074](https://jira.cubrid.org/browse/CBRD-28074) | [OOS] 병렬 heap scan의 SQL trace에서 oos time이 scan time보다 크게 표시될 수 있는 문제를 확인한다 | 병렬 heap scan의 trace에서 `oos time`이 scan `time`보다 크게 나올 수 있다는 리뷰 지적을 확인합니다. | OOS 완료 일정의 확인 항목입니다. | 실제로 생기는지 확인하고, 필요하면 수정합니다. | 12/18 |
| [CBRD-28187](https://jira.cubrid.org/browse/CBRD-28187) | [OOS] [TODO] OOS 읽기의 head page sector 할당 확인을 없애거나 더 싼 감지로 바꿀 수 있는지 판단한다 | OOS 읽기에서 head page의 sector 할당 확인이 fetch 시간의 절반을 차지합니다. 없앨 수 있는지, 더 싼 감지로 바꿀 수 있는지 판단합니다. | OOS 완료 일정의 성능 판단 항목입니다. | 판단을 내리고, 필요하면 수정합니다. | 12/18 |
| [CBRD-28536](https://jira.cubrid.org/browse/CBRD-28536) | [OOS] [Survey] Heap Overflow (REC_BIGONE) 잔존 경로 조사와 제거 방향: 클래스 객체 단일 예외 | OOS 도입 뒤에도 heap에 남은 `REC_BIGONE` 경로를 조사하고, 클래스 객체만 예외로 두는 방향을 정리합니다. | 조사가 거의 끝났습니다. | 조사 결론을 정리하고 Resolve합니다. | 12/18 |

### 2-3. OOS 완료 일정에 따라 12/31까지 처리 (4건)

12/02에 공유드린 OOS 완료 일정에서 12/28~31에 처리해 연내 마감하기로 한 성능 항목입니다. 12/18 기준을 넘으므로, 이 일정이 어렵다면 말씀해 주세요.

| 번호 | 제목 | 내용 | 유지 이유 | RESOLVED까지 남은 단계 | 목표일 |
|---|---|---|---|---|---|
| [CBRD-28064](https://jira.cubrid.org/browse/CBRD-28064) | [OOS] [TODO] OOS 값 읽기의 값당 CPU 비용 감소 | PR #7990 성능 기준에서 모든 컬럼 읽기(Q5)가 −6.05%로 목표(2%) 밖에 남아, 값 하나를 읽는 비용을 줄입니다. | OOS 완료 일정에서 연내 마감으로 잡은 성능 항목입니다. | 수정, PR, 리뷰, 머지가 남았습니다. | 12/31 |
| [CBRD-28278](https://jira.cubrid.org/browse/CBRD-28278) | [OOS] PR #7990 최종 리뷰의 성능 후속 묶음: latch 범위, 행 단위 부가 비용, 회수 로그 | PR #7990 최종 리뷰에서 나온 성능 항목을 한 이슈로 묶어 측정하고 줄입니다. | OOS 완료 일정에서 연내 마감으로 잡은 성능 항목입니다. | 수정, PR, 리뷰, 머지가 남았습니다. | 12/31 |
| [CBRD-28312](https://jira.cubrid.org/browse/CBRD-28312) | [OOS] 서버 측 INSERT·UPDATE가 행마다 레코드 버퍼와 OOS 부가 자료를 glibc malloc/free로 할당·해제한다 | OOS가 copy area 풀 재사용을 스택 지역 버퍼로 바꾸면서 서버 측 INSERT·UPDATE가 행마다 malloc/free를 합니다. 비용을 측정하고 재사용 여부를 정합니다. | OOS 완료 일정에서 연내 마감으로 잡았습니다. 작업이 단순합니다. | 수정, PR, 리뷰, 머지가 남았습니다. | 12/31 |
| [CBRD-27350](https://jira.cubrid.org/browse/CBRD-27350) | [OOS] [TODO] Add a dedicated OOS category to cubrid spacedb | `cubrid spacedb -p`에 OOS 전용 행을 추가해 OOS 파일 공간을 heap과 나눠 보이게 합니다. | OOS 완료 일정에서 연내 마감으로 잡았습니다. 작업이 단순합니다. | 수정, PR, 리뷰, 머지가 남았습니다. | 12/31 |

### 2-4. 직접 정리할 이슈 (3건)

| 번호 | 제목 | 내용 | 유지 이유 | RESOLVED까지 남은 단계 | 목표일 |
|---|---|---|---|---|---|
| [CBRD-28507](https://jira.cubrid.org/browse/CBRD-28507) | [UNIT TEST] ctest가 빌드한 엔진 대신 설치본의 엔진 라이브러리와 유틸리티를 검증한다 | 단위 테스트가 빌드 트리 대신 `$CUBRID/lib`의 예전 라이브러리를 로드해 엉뚱한 엔진을 검증합니다. | 중요도가 낮아 제가 직접 정리할 수 있습니다. | 직접 정리(종료)합니다. | 12/18 |
| [CBRD-27877](https://jira.cubrid.org/browse/CBRD-27877) | 손상된 heap 레코드의 가변 필드 offset 및 VOT 순회 경계 검사 보강 | 가변 필드 offset과 VOT 순회에 레코드 경계 검사가 없어, 손상된 레코드에서 범위 밖을 읽을 수 있습니다. | 중요도가 낮아 제가 직접 정리할 수 있습니다. | 직접 정리(종료)합니다. | 12/18 |
| [CBRD-27876](https://jira.cubrid.org/browse/CBRD-27876) | 짧은 heap 레코드를 읽을 때 재사용한 속성 캐시의 불일치 처리 | 재사용한 속성 캐시로 짧은 레코드의 layout을 만들어, 오류 경로에서 debug assertion으로 종료될 수 있습니다. | 중요도가 낮아 제가 직접 정리할 수 있습니다. | 직접 정리(종료)합니다. | 12/18 |

### 2-5. OOS 상위 EPIC (1건, 12/03 Resolve 완료)

| 번호 | 제목 | 내용 | 유지 이유 | RESOLVED까지 남은 단계 | 목표일 |
|---|---|---|---|---|---|
| [CBRD-26357](https://jira.cubrid.org/browse/CBRD-26357) | [EPIC] [OOS] 대용량 컬럼 Out-of-Line 저장 구조(OOS) 도입 | OOS 기능 전체를 다루는 상위 EPIC입니다. 본 기능은 PR #7990으로 develop에 머지됐고, 남은 작업은 하위 EPIC(CBRD-26978)에 있습니다. | 본 기능은 PR #7990으로 develop에 머지됐습니다. 아직 열린 하위 작업은 기록용 Spec 문서(CBRD-28315) 하나뿐이고, 남은 OOS 후속 작업은 CBRD-26978에서 관리합니다. | 12/03에 CBRD-28315를 종료하고 Resolved(Fixed, Fix Version guava)로 처리했습니다. | 완료 (12/03) |
