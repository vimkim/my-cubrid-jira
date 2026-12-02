# [OOS] [POC] 시스템 카탈로그 행의 REC_BIGONE 제거: 클래스 객체 외 OOS 전환 검증

**한 줄 요약**: `CBRD-28536` 조사에서 제안한 원칙("클래스 객체 외 heap 레코드는 `REC_BIGONE`이 될 수 없다")이 실제로 성립하는지, 시스템 카탈로그 행을 OOS로 옮기는 POC로 검증하고 성능을 측정한다. 결과로 제품 코드의 변경 범위와 `REC_BIGONE` 코드 정리 범위를 정한다.

## Issue Triage

**이슈 수행 목적**: 클래스 객체(root class heap의 레코드)를 제외한 모든 heap 레코드가 `REC_BIGONE` 없이 OOS로 저장되도록 바꿀 수 있음을 POC로 입증한다. 바꿔야 할 쓰기 경로, 함께 고쳐야 할 결함, 성능 영향, vacuum/MVCC의 `REC_BIGONE` 분기 정리 범위를 확정해 제품화 작업의 근거로 삼는다.

**이슈 수행 이유**: OOS 병합 후에도 시스템 카탈로그 행은 heap overflow 파일(`FILE_MULTIPAGE_OBJECT_HEAP`)에 큰 레코드를 쓴다. 그래서 heap에는 큰 레코드를 다루는 방식이 OOS와 `REC_BIGONE` 두 가지 공존하고, `REC_BIGONE` 쪽의 MVCC 삭제 표시, 버전 조회, vacuum 정리 경로도 계속 유지해야 한다. `CBRD-28536`에서 클래스 객체만 예외로 남기고 나머지를 OOS로 옮기자고 제안했으며, 이 제안이 코드로 성립하는지와 비용이 얼마인지는 POC로만 확인할 수 있다.

**영향**: 대상은 큰 뷰 정의, 트리거, 리스트 파티션, PL/CSQL 소스, 히스토그램, 컬럼이 많은 테이블의 카탈로그 행이다. 사용자 테이블 데이터와 SQL 동작은 바뀌지 않는다. 전환하면 이 행들의 쓰기 WAL과 값을 읽지 않는 스캔 비용이 줄고(`CBRD-28537` 실측), heap의 `REC_BIGONE` 처리가 MVCC를 쓰지 않는 클래스 객체 한 경로로 줄어 vacuum/MVCC 코드를 정리할 수 있다. 반대로 OOS 클라이언트 fetch의 이중 읽기(`CBRD-28550`)를 고치지 않고 전환하면 PL/CSQL 호출의 page fetch가 약 24% 늘어나므로 `CBRD-28550`이 선행 조건이다.

**이슈 수행 방안**: `CBRD-28536`의 제안 결정(클래스 객체 단일 예외, workspace 경로와 catcls 경로 전환)을 따른다. 아래 Phase 0–3으로 진행하며 Phase 0–2는 완료했다(클래스 객체 외 `REC_BIGONE` 0건, 정합성 확인, 성능 퇴행은 값 전체 읽기의 소폭 증가뿐). 제품 코드의 형태(토글 제거, assert 위치, 호환성 처리)는 Phase 3 결과로 정한다.

---

## AI-Generated Context

## Description

기준 리비전: `develop` `95d0fdc4cc` 위의 로컬 POC 브랜치. POC 변경은 환경 변수 `CUBRID_POC_SYSCLASS_OOS=1`일 때만 동작하는 실험 코드이며 공개 브랜치에 올리지 않았다. 측정 방법과 원자료는 `CBRD-28536`과 같은 방식(release 빌드, 페이지 크기 16KiB/4KiB, 객체 종류별 10개, page fetch는 csql `SHOW EXEC STATISTICS`의 `data_page_fetches`)이다.

### 배경: 카탈로그 행의 두 쓰기 경로

| 경로 | 해당 클래스 | 현재 `REC_BIGONE`이 생기는 이유 |
|---|---|---|
| workspace (`locator_finalize_oos_record`) | `_db_trigger`, `_db_stored_procedure_code`, `_db_histogram` 등 | 시스템 클래스를 OOS 변환에서 제외한다(`oid_is_system_class`). bigone 거절 조건도 시스템 클래스를 예외로 둔다 |
| catcls (`catcls_put_or_value_into_record` → `heap_update_logical`) | `_db_query_spec`, `_db_partition`, `_db_class` | 클래스 객체를 SQL용 카탈로그 행으로 옮겨 적을 때 레코드를 직접 조립해 OOS 변환을 거치지 않는다 |

### Phase 0: 남은 생성 경로 탐지 (완료)

`heap_ovf_insert`/`heap_ovf_update`를 부르는 6곳에 감지 코드를 넣고, 압축되지 않는 무작위 문자열로 만든 시나리오를 CS/SA, 16KiB/4KiB에서 실행했다. CS와 SA 결과는 같았다.

| 클래스 | 경로 | 레코드 길이 | 16KiB | 4KiB |
|---|---|---|---|---|
| `_db_query_spec` (20KB 뷰, `ALTER VIEW`) | catcls | 20,368 / 21,380 | 발생 | 발생 |
| `_db_trigger` (20KB 트리거 동작) | workspace | 20,164 | 발생 | 발생 |
| `_db_partition` (값 2000개 리스트 파티션) | catcls | 56,096 | 발생 | 발생 |
| `_db_stored_procedure_code` (30KB PL/CSQL) | workspace | 약 64,700 | 발생 | 발생 |
| `_db_histogram` (1000버킷) | workspace | 40,128 / 72,128 | 발생 | 발생 |
| `_db_class` (250컬럼, `ADD COLUMN`) | catcls | 4,220 / 4,236 | 없음 | 발생 |

`createdb`, 최대 길이 코멘트, 삭제 경로에서는 0건이었다.

### Phase 1: workspace 경로 전환 (완료)

OOS 제외 판단(`oid_is_oos_excluded_class`)을 root class만 제외하도록 좁혔다. `locator_finalize_oos_record`와 bigone 거절 조건이 이 함수를 함께 쓴다. `_db_histogram` 제외 해제(`CBRD-28537`의 POC)는 여기에 흡수했다.

- **결과**: 탐지 시나리오에서 workspace 경로 클래스의 `REC_BIGONE`은 0건이 되었다.
- **발견한 결함**: 4KiB 페이지에서 1024B 코멘트가 있는 serial을 만들면 서버가 assert로 종료했다(`or_mvcc_set_header`). 클라이언트가 보낸 레코드를 서버에서 OOS로 다시 만드는 `heap_prepare_oos_record`가 MVCC를 쓰지 않는 클래스(`_db_serial` 등)의 헤더를 MVCC 헤더 크기로 쓰려 했기 때문이다. POC에서 MVCC 비활성 클래스는 MVCC 플래그를 옮기지 않도록 고쳤다. 사용자 테이블에는 MVCC 비활성 클래스가 없어 지금까지 드러나지 않았으며, 제품 코드에 반드시 포함해야 한다.

| 측정 (page fetch, 변경 전 → Phase 1 + `CBRD-28550` 수정) | 16KiB | 4KiB |
|---|---|---|
| 프로시저 10개 호출 | 410 → 420 | 676 → 620 |
| 트리거 이름만 읽는 스캔 | 35 → 5 | 69 → 8 |
| 프로시저 소스 전체 읽기 | 56 → 45 | 182 → 108 |
| 트리거 동작 전체 읽기 | 35 → 45 | 69 → 88 |
| 객체 생성 WAL | 차이 3KB 이내 | 차이 3KB 이내 |

`CBRD-28550` 수정 없이는 프로시저 호출이 410 → 510, 676 → 830으로 늘었다.

### Phase 2: catcls 경로 전환 (완료)

catcls가 조립한 레코드를 쓰는 세 곳(`catcls_insert_instance`, `catcls_update_instance`, `catcls_update_class_stats`)에서, 레코드를 heap에 쓰기 직전에 workspace 경로와 같은 OOS 변환(`heap_prepare_oos_record`, `heap_oos_finalize_record`)을 거치게 했다. 인덱스 갱신에는 변환 전 레코드를 그대로 쓴다. catcls 내부에서 기존 행을 읽는 곳은 모두 OOS 값을 펼쳐 받는 방식(`HEAP_RECDES_CONSUME_RAW_BYTES`)이라 고칠 필요가 없었다. 갱신 시 이전 값의 OOS 체인 회수는 heap 갱신 계층이 이미 처리한다.

- **탐지**: 위 시나리오 전체에서 클래스 객체 외 `REC_BIGONE` 0건 (16KiB, 4KiB, CS/SA).
- **정합성**: 뷰 생성 → `ALTER VIEW` → 서버 재시작 → 삭제 동안 뷰 결과 길이, `_db_query_spec.spec`, 파티션 pruning과 `_db_partition.pvalues`, 컬럼 코멘트가 모두 맞았다. 삭제 후 `cubrid checkdb` 정상. 단 checkdb는 아직 OOS 참조를 검사하지 않는다(`CBRD-28275`).
- **성능**: release 빌드, `CBRD-28550` 수정 포함. 단위는 page fetch(버퍼가 찬 상태), WAL은 객체 1개당 KB다.

| 측정 (변경 전 → Phase 2) | 16KiB | 4KiB |
|---|---|---|
| `ALTER VIEW` WAL | 145 → 107 (−26%) | 147 → 113 (−23%) |
| 250컬럼 테이블 `ADD COLUMN` WAL | 1,763 → 1,761 | 1,822 → 1,732 (−5%) |
| 뷰·파티션·테이블 생성 WAL | 차이 3KB 이내 | 차이 3KB 이내 |
| `_db_query_spec` 값을 읽지 않는 스캔 | 42 → 12 | 97 → 21 |
| `_db_partition` 값을 읽지 않는 스캔 | 21 → 5 | 54 → 8 |
| `_db_query_spec.spec` 전체 읽기 | 39 → 49 | 92 → 126 |
| 파티션 테이블 조회 (pruning) | 27 → 27 | 36 → 36 |
| 버퍼가 빈 상태의 `_db_partition` 스캔 디스크 읽기 | 17 → 5 | 50 → 8 |
| heap + OOS 페이지 (`_db_query_spec`, 뷰 10개) | 25 → 26 | 73 → 74 |

  - **쓰기**: 생성은 같고, 큰 행을 고쳐 쓰는 `ALTER`에서 WAL이 줄었다. `REC_BIGONE` 갱신은 overflow 페이지 전체를 다시 기록하지만 OOS는 바뀐 값의 체인만 새로 쓰기 때문이다.
  - **값을 읽지 않는 스캔**: `REC_BIGONE` 행은 스캔할 때 레코드 전체를 조립하느라 overflow 페이지를 모두 읽는다. 변경 전 `_db_query_spec`에서 값을 읽지 않는 스캔과 전체 스캔의 page fetch가 거의 같았던(42 대 39) 것은 이 때문이며, OOS 전환 후에는 heap 페이지만 읽는다.
  - **값 전체 읽기**: 값 하나당 page fetch가 16KiB에서 약 1, 4KiB에서 약 3 늘었다. OOS chunk가 한 페이지보다 작아 4KiB에서 chunk 수가 페이지 수보다 많기 때문이며, Phase 1의 트리거 동작 읽기(35 → 45)와 같은 성격이다. 버퍼가 빈 상태의 디스크 읽기는 같다(32, 83). 뷰 정의는 질의 컴파일 때 클래스 객체에서 읽고 `_db_query_spec`은 카탈로그 조회에서만 읽으므로, 이 증가는 일반 질의 처리에 영향이 없다.
  - **공간**: 같다.

### Phase 3: 남은 확인 (예정)

1. vacuum과 MVCC 조회의 `REC_BIGONE` 분기가 클래스 객체 외에는 도달하지 않음을 assert로 확인하고, 정리 범위를 정한다. 클래스 객체는 MVCC를 쓰지 않으므로 vacuum 대상이 아니다.
2. HA 복제에서 OOS가 들어 있는 `_db_serial` 행의 적용 경로(`replication.c`)를 확인한다. serial 행 갱신 방식을 바꾸는 `CBRD-28292`와 겹치는지도 본다.
3. 기존 DB 호환성: 이미 `REC_BIGONE`으로 저장된 카탈로그 행은 그대로 읽혀야 한다. OOS 저장 형식의 부팅 검사(`OOS-ADR-0006`)와의 관계를 정한다.
4. OOS 값 전체 읽기의 page fetch 증가(4KiB에서 값당 약 3)가 chunk 배치로 줄어드는지 본다. 사용자 테이블에도 해당하므로 필요하면 별도 이슈로 나눈다.

### 완료 기준

- 탐지 시나리오, 기존 OOS 테스트, QA 회귀에서 클래스 객체 외 `REC_BIGONE` 0건.
- 카탈로그 경로의 WAL과 page fetch가 `CBRD-28550` 적용 기준으로 변경 전보다 설명되지 않게 나빠지지 않음.
- Phase 3 항목마다 결론(제품 코드에 넣을 것, 별도 이슈로 나눌 것)이 정리됨.

### 관련 이슈

- `CBRD-26978`: 상위 에픽
- `CBRD-28536`: `REC_BIGONE` 잔존 경로 조사와 제거 방향 (이 POC의 근거)
- `CBRD-28537`: `_db_histogram` OOS POC (제품 코드 없이 Phase 1에 흡수)
- `CBRD-28550`: OOS 클라이언트 fetch 이중 읽기 수정 (선행 조건)
- `CBRD-27924`: SA `compactdb`의 사용자 테이블 `REC_BIGONE` (별도 진행)
- `CBRD-28275`: checkdb의 OOS 참조 검사 (정합성 근거 보강)
- `CBRD-28292`: serial 행 갱신의 제자리 쓰기 일원화 (Phase 3의 serial 확인과 관련)
