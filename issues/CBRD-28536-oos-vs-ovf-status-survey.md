# [OOS] [Survey] Heap Overflow (REC_BIGONE) 잔존 경로 조사와 제거 방향: 클래스 객체 단일 예외

**한 줄 요약**: OOS 도입 후에도 heap에 남아 있는 heap overflow (`REC_BIGONE`) 저장 경로를 조사했다. 그 결과를 바탕으로 "heap 레코드는 `REC_BIGONE`이 될 수 없다"는 원칙을 세우고, 클래스 객체 레코드만 예외로 남기자는 제안과 그 근거를 정리한다.

## Issue Triage

**이슈 수행 목적**: heap에서 큰 레코드를 저장하는 방식을 OOS 하나로 통일할 범위를 정한다. 예외로 남길 대상과 이유, 전환할 대상과 후속 작업을 PM 검토로 확정한다.

**이슈 수행 이유**: OOS 병합 후 사용자 테이블은 SQL, workspace, `loaddb`, CS `compactdb` 경로에서 `REC_BIGONE`을 만들지 않는다. 그러나 시스템 카탈로그, 클래스 객체, SA `compactdb`는 여전히 heap overflow 파일(`FILE_MULTIPAGE_OBJECT_HEAP`)에 큰 레코드를 쓴다. 그래서 heap에는 큰 레코드를 다루는 방식이 OOS와 `REC_BIGONE` 두 가지 공존한다. `REC_BIGONE` 쪽은 MVCC 삭제 표시, 버전 조회, vacuum 정리 경로까지 계속 유지하고 검증해야 한다. PM은 필요하면 `createdb`의 레코드 생성 로직까지 재설계해도 된다고 제안했으므로, 어디까지 걷어낼 수 있는지 판단할 근거가 필요하다.

**영향**: `_db_histogram` 40KB, `_db_partition` 35KB, `_db_query_spec`과 `_db_trigger` 20KB, 클래스 객체 20–75KB 레코드에서 `REC_BIGONE` 기록을 실측했다. 사용자 테이블에서는 SA `compactdb -S`(`CBRD-27924`)만 남았다. 원칙이 없으면 새 쓰기 경로가 생길 때마다 `REC_BIGONE`이 다시 나타날 수 있고, heap, vacuum, HA 적용 코드의 `REC_BIGONE` 분기도 계속 유지해야 한다. 성능 이득은 제한적으로 예상하며(§6), 이 작업의 주된 가치는 저장 경로 단일화와 검증 범위 축소다.

**이슈 수행 방안**: 조사는 완료했다. 아래 §1의 제안 결정을 PM 검토로 확정한다. 코드 변경은 신규 POC 서브태스크, `CBRD-27924`, `CBRD-28537`에서 나누어 진행한다.

---

## AI-Generated Context

## Description

기준 리비전: 런타임 계측은 `origin/develop` `f729ca4c24` (`debug_gcc` 빌드), 이후 코드 확인은 `develop` `3d9a7b4ea8` 기준이다.

### 1. 제안 결정 요약

| # | 구분 | 내용 |
|---|---|---|
| 1 | 원칙 | heap 레코드는 `REC_BIGONE`이 될 수 없다. 큰 값은 OOS로 보내고, 그래도 heap 한계(`heap_Maxslotted_reclength`)를 넘는 행은 거절한다 |
| 2 | 유일한 예외 | 클래스 객체 레코드: root class heap의 레코드(`OID_IS_ROOTOID (class_oid)`) |
| 3 | 전환 대상 | 핵심 11개 카탈로그, workspace 경로로 기록되는 시스템 클래스, SA `compactdb -S` |
| 4 | 범위 밖 | heap이 아닌 `overflow_file.c` 사용처(B-tree 오버플로 키, 외부 정렬, extendible hash)와 `FILE_CATALOG`의 자체 overflow 페이지 |

`overflow_file.c` 모듈 자체는 남는다. 대신 heap의 `REC_BIGONE` 처리는 "MVCC를 쓰지 않는 클래스 객체" 한 경로로 줄어든다.

### 2. 클래스 객체를 예외로 남기는 이유

OOS는 heap 레코드의 정규 포맷 위에서 동작하며, 다음 세 전제가 함께 필요하다.

1. **정규 레이아웃**: record header, 가변 오프셋 테이블(VOT), 고정 길이부, 가변 길이부 순서로 구성된다. VOT 항목의 `IS_OOS` 비트가 해당 값 자리에 24B stub(OOS 체인 참조)이 있음을 표시한다.
2. **레이아웃을 기술하는 클래스 표현**: 각 VOT 항목이 어느 컬럼이고 타입, 크기, `STORAGE` 정책이 무엇인지를 `OR_CLASSREP`에서 얻는다. OOS 변환은 `heap_classrepr_get` (`src/storage/heap_oos.cpp:135`)과 `heap_attrinfo_start` (`src/storage/heap_file.c:14945`)로 이를 조회한 뒤 큰 값부터 OOS로 보낸다.
3. **stub을 해석하는 독자**: stub을 실제 값으로 바꾸는 Resolve는 attribute 계층(`heap_attrinfo_read_dbvalues`)에서만 일어난다. 레코드 바이트를 통째로 넘길 때는 Expand를 명시적으로 호출한다.

클래스 객체 레코드는 1번의 겉모양은 같지만 2번과 3번을 만족하지 않는다.

- **클래스 표현이 없다.** 클래스 객체 레코드의 레이아웃은 카탈로그의 `OR_CLASSREP`이 아니라, 코드에 고정된 메타클래스 `tf_Metaclass_class` (`src/object/transform.c:225`)와 직렬화 함수 `put_class_varinfo`, `class_to_disk` (`src/object/transform_cl.c:3659, 3871`)로만 정의된다. 따라서 기존 OOS 변환을 그대로 쓸 수 없고, 이 레코드 전용 변환 로직을 새로 만들어야 한다.
- **독자가 stub을 모른다.** 클래스 객체는 클라이언트(`tf_disk_to_class`)와 서버의 여러 파서(`orc_diskrep_from_record`, `or_get_classrep`, `orc_subclasses_from_record`, catcls 등)가 attribute 계층을 거치지 않고 `OR_BUF`로 직접 읽는다. 서버의 `heap_get_class_record` 호출만 38곳, `or_class_rep_dir` 15곳이다(grep 기준). 이 독자들이 VOT 오프셋을 따라가다 stub을 만나면 24B 참조를 구조체로 잘못 해석한다. 모든 진입점 앞에 Expand를 넣어야 하고, 하나라도 빠지면 스키마 전체가 깨진다.
- **커지는 값이 항상 읽히는 값이다.** 클래스 객체를 크게 만드는 것은 컬럼 정의 목록(`attributes`)이나 뷰 정의 같은 중첩 구조체 집합이다. 클래스를 읽을 때는 이 목록이 항상 필요하므로, OOS로 옮겨도 "읽지 않는 큰 컬럼을 건너뛴다"는 OOS의 이점이 생기지 않는다. 저장 위치만 overflow 파일에서 OOS 파일로 바뀐다.

`createdb` 재설계로는 이 문제가 풀리지 않는다. `createdb`는 클래스 객체를 만드는 여러 호출자 중 하나일 뿐이고, 레이아웃 기술 방식과 독자 쪽 문제는 그대로 남는다. 실제로 16KiB `createdb`는 이미 `REC_BIGONE` 0건으로 통과하며(§8.3), 4KiB에서 생기는 `REC_BIGONE`도 클래스 객체 갱신 때문이다.

### 3. 예외로 남겨도 정리 효과를 대부분 얻는 이유

`REC_BIGONE` 처리 코드는 두 층으로 나뉜다. 큰 레코드를 저장하고 읽는 기본 층, 그리고 MVCC 클래스에서만 쓰는 수명 관리 층이다.

- **MVCC 클래스의 `REC_BIGONE`**: 삭제할 때 overflow 첫 페이지의 MVCC 헤더에 delete ID를 쓴다(`heap_delete_bigone`의 `is_mvcc_op` 분기). 갱신할 때는 이전 버전을 스냅샷 독자를 위해 남기고, 조회할 때마다 가시성을 판정하며, 나중에 vacuum이 정리한다(`src/query/vacuum.c`의 `REC_BIGONE` 분기와 `heap_ovf_delete`).
- **클래스 객체**: root class는 MVCC 비활성 클래스다(`mvcc_is_mvcc_disabled_class`, `src/transaction/mvcc.c:631`). 갱신은 제자리 덮어쓰기이고 삭제는 즉시 제거이며, 동시 접근은 스키마 잠금으로 막는다. vacuum은 MVCC 연산 로그(`LOG_IS_MVCC_OPERATION`, `src/transaction/mvcc.h:270`)만 수집하므로 클래스 객체 레코드를 다루지 않는다.

따라서 예외를 클래스 객체 하나로 좁히면 수명 관리 층(heap의 MVCC `REC_BIGONE` 분기, vacuum의 `REC_BIGONE` 정리)은 도달할 수 없는 코드가 되어 제거하거나 assert로 막을 수 있다. 반대로 `_db_histogram`처럼 MVCC가 켜져 있고 자주 갱신되는 클래스를 예외로 남기면 이 층 전체를 계속 유지해야 한다. vacuum이 클래스 객체의 `REC_BIGONE`에 도달하지 않는다는 판단은 코드 구조에 근거한 것이며, POC에서 assert로 확인한다.

MVCC 비활성 여부는 OOS 사용 가능 여부와 무관하다. MVCC 비활성 클래스와 SA 모드는 OOS 스펙의 즉시 회수 경로(커밋 시 청크 회수)로 OOS를 쓸 수 있다. SA 모드는 모든 클래스를 MVCC 없이 처리하는데(`heap_insert_logical`, `heap_delete_logical`의 비 `SERVER_MODE` 분기), SA `loaddb -S`는 OOS로 정상 저장된다. `CBRD-28073` 이전에는 MVCC 비활성 클래스인 `_db_serial`의 코멘트도 실제로 OOS로 옮겨졌다. 정리하면 MVCC는 "예외로 남겼을 때 남는 코드가 적다"는 근거이고, "클래스 객체를 OOS로 바꾸기 어렵다"는 근거는 §2의 구조 문제다.

### 4. 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| 클래스 객체도 OOS로 전환 | 전용 변환 로직, 서버 파서 진입점 전체의 Expand, 클라이언트 fetch 경로, `createdb` 부트스트랩 순서까지 바꿔야 한다. 오류가 나면 스키마 전체가 손상된다. 얻는 것은 저장 위치 변경뿐이다(§2) |
| DDL 시점에 heap 한계를 넘는 클래스를 거절 | 지금 만들 수 있는 스키마(250컬럼과 코멘트, 20KB 뷰)를 못 만들게 되는 기능 회귀다 |
| 클래스 객체 레코드 전체를 OOS 체인 하나에 저장 | heap 계층이 투명하게 복원하면 독자 문제는 없다. 그러나 `REC_BIGONE`의 저장소만 OOS 파일로 바꾼 것이고, heap에 새 레코드 형식과 MVCC 비활성용 회수 경로를 새로 구현해야 한다. 이점은 overflow 파일 타입 하나를 줄이는 것뿐이다 |

### 5. 예외 외 경로의 처리 계획

| 대상 | 현재 | 예외로 남기지 않는 이유 | 처리 |
|---|---|---|---|
| 핵심 11개 카탈로그 (`_db_class`, `_db_query_spec` 등) | `catcls_put_or_value_into_record()`가 레코드를 직접 조립해 OOS 변환을 우회한다 | `OR_CLASSREP`이 있는 정규 포맷 클래스다. MVCC가 활성이라 남기면 수명 관리 층도 남는다. 클래스 객체를 SQL 뷰용으로 옮겨 적은 사본이다 | 조립한 레코드를 기존 OOS 변환(`heap_prepare_oos_record`)에 통과시킨다. catcls 내부 독자가 stub을 Resolve하는지 확인한다 |
| workspace 경로로 기록되는 시스템 클래스 (`_db_histogram`, `_db_trigger`, `_db_stored_procedure_code`, `_db_ha_apply_info` 등) | `locator_finalize_oos_record()`의 `oid_is_system_class()` 제외와 bigone 거절 예외(`heap_file.c:15593-15599`) | 실측 `REC_BIGONE`이 가장 많은 곳이다. `_db_stored_procedure_code`의 `scode`/`ocode`는 `varchar(1073741823)`(`schema_system_catalog_install.cpp:892-894`)라 큰 PL/CSQL 프로시저는 heap 한계를 넘을 수 있다(미실측). `_db_ha_apply_info.copied_log_path`는 `varchar(4096)`이라 4KiB 페이지에서 한계를 넘을 수 있다 | 제외 조건을 `OID_IS_ROOTOID`로 좁힌다. 서버 측 raw 독자를 조사한다. `_db_histogram` 고유 검증(lockless 조회, 반복 통계 갱신 비용)은 `CBRD-28537`에서 한다 |
| SA `compactdb -S` | 사용자 테이블에 `REC_BIGONE`을 기록한다(24KB 실측) | 원칙을 직접 위반하는 결함이다 | `CBRD-27924` |
| HA 복제 적용 (`xlocator_repl_force`) | master 레코드 이미지를 그대로 저장한다 | master가 원칙을 지키면 replica도 지켜진다 | 거절 대신 debug assert로 확인한다. replica에서 거절하면 복제가 멈추기 때문이다 |

원칙의 강제는 두 곳에서 한다. bigone 거절 조건의 예외를 `!oid_is_system_class` 에서 `!OID_IS_ROOTOID` 로 좁히고, heap 계층에서 `REC_BIGONE`을 쓰는 지점에는 클래스 객체만 허용하는 assert를 둔다. 후자는 `CBRD-27924`의 `heap_may_write_bigone` debug assert(미병합)를 확장한다.

### 6. 성능에 대한 판단

- 클래스 객체와 카탈로그는 클라이언트 workspace와 서버 classrepr 캐시 덕분에 평상시 DML에서 거의 읽히지 않는다. 처리량 영향은 미미할 것으로 예상한다.
- 이득이 날 수 있는 곳: 큰 컬럼을 빼고 조회하는 카탈로그 뷰(`db_vclass`, 프로시저 목록 등), 그리고 공간이다. overflow는 레코드마다 페이지 단위로 할당하므로 17KB 레코드가 2페이지를 쓴다.
- 손해가 날 수 있는 곳: 값 전체가 필요할 때의 Expand 복사와 청크마다 붙는 32B 헤더다.
- POC에서 측정할 항목: `createdb` 시간, 250컬럼 테이블 DDL, 반복 `UPDATE STATISTICS`(`CBRD-28537`과 공유), 카탈로그 뷰 조회, `spacedb` 결과.

### 7. 후속 POC 계획 (신규 서브태스크 예정)

1. **Phase 0**: 클래스 객체 외 `REC_BIGONE` 금지 assert를 넣고, §8의 실측 시나리오와 `createdb`(4KiB, 16KiB)로 남은 생성 경로를 모두 찾는다. 변경 전 성능 기준선도 이때 측정한다.
2. **Phase 1**: workspace 경로 시스템 클래스의 제외 조건을 `OID_IS_ROOTOID`로 좁힌다.
3. **Phase 2**: catcls 경로를 OOS 변환에 통과시킨다.
4. **Phase 3**: 성능을 다시 측정하고, vacuum `REC_BIGONE` 분기의 도달 불가를 확인한 뒤 제거 범위를 확정한다.

완료 기준: 위 시나리오, 기존 OOS 테스트, QA 회귀에서 클래스 객체 외 `REC_BIGONE` 0건, 그리고 측정 항목에서 성능 회귀가 없어야 한다.

### 8. 조사 근거

#### 8.1 저장 경로별 OOS vs. Heap Overflow (`REC_BIGONE`) 현황표

| 대상 / 경로 | 실제 저장 방식 | 제어 지점 (소스 근거) | 비고 |
|---|---|---|---|
| System Catalog B-tree/Hash/Heap 메타데이터 (`FILE_CATALOG`) | `PAGE_CATALOG` (`is_overflow_page`) | `src/storage/system_catalog.c` | OOS 및 `FILE_MULTIPAGE_OBJECT_HEAP`와 완전히 분리됨 |
| 핵심 11개 카탈로그 (`ct_Classes[]`: `_db_class`, `_db_attribute`, `_db_domain`, `_db_method`, `_db_methsig`, `_db_metharg`, `_db_methfile`, `_db_query_spec`, `_db_index`, `_db_index_key`, `_db_partition`) | 인라인 또는 `REC_BIGONE` (`FILE_MULTIPAGE_OBJECT_HEAP`) | `src/object/transform.c:531-543`, `src/storage/catalog_class.c:3938, 3955, 4268, 4285, 4531, 4545` | `catcls_put_or_value_into_record()`가 `heap_insert_logical()`/`heap_update_logical()`을 직접 호출해 OOS 변환 경로를 우회함 |
| 클래스 객체 (`OID_IS_ROOTOID(class_oid)`) | 인라인 또는 `REC_BIGONE` | `src/transaction/locator_sr.c:6764-6794, 9644-9648`, `src/storage/heap_oos.cpp:57-62`, `src/transaction/mvcc.c:631-656` | OOS 전환/검증/오류정리 대상에서 제외되며 MVCC도 비활성. 4KiB `createdb`, 20KB 뷰, 250컬럼 테이블, 1000B 코멘트 다중 컬럼에서 `REC_BIGONE` 생성 |
| 기타 캐시 시스템 클래스 (`_db_trigger`, `_db_partition`, `_db_histogram`, `_db_serial`, `_db_stored_procedure`, `_db_ha_apply_info`, `_db_collation`, `_db_user` 등) | 인라인 또는 `REC_BIGONE` | `src/storage/oid.c:87-117, 386-391`, `src/transaction/locator_sr.c:6764-6794`, `src/storage/heap_file.c:15593-15599` | `oid_is_system_class()`가 참이므로 `locator_finalize_oos_record()`에서 OOS 전환이 차단되고, `ER_HEAP_OOS_OVERPASS_MAXOBJ_SIZE` 거절에서도 제외됨 |
| 사용자 테이블 — SQL DML / Workspace (`insert_execution_mode=0`) / `loaddb -S` / `loaddb -C` / `compactdb -C` | OOS (`REC_BIGONE` 불가) | `src/transaction/locator_sr.c:6764-6794`, `src/storage/heap_file.c:15593-15599` | 16KiB에서 6KB 데이터는 OOS 저장, 17.5KB `BIT(140000)` 단일 인라인 레코드는 `ER_HEAP_OOS_OVERPASS_MAXOBJ_SIZE`로 거절 |
| 사용자 테이블 — `compactdb -S` (SA 모드) | `REC_BIGONE` 잔존 (`CBRD-27924`) | `src/storage/heap_file.c` (`heap_update_home` -> `heap_ovf_insert`) | `gap_rows` (3KB `BIT VARYING` + lazy ADD COLUMN 21KB default)에서 `rec_len=24056`으로 `REC_BIGONE` 기록 실측 (`ABORT_ON_HEAP_OVF=1` 시 `SIGABRT`) |

`overflow_file.c`의 heap 외 사용처: B-tree 오버플로 키(`src/storage/btree.c:2170, 4380`), 외부 정렬(`src/storage/external_sort.c:2129`), B-tree 정렬 적재(`src/storage/btree_sort.c:1647`), extendible hash(`src/storage/extendible_hash.c:1924`). 모두 heap 레코드가 아니고 MVCC 수명 관리와 무관하므로 이번 원칙의 범위 밖이다.

#### 8.2 `_db_serial` vs. `_db_histogram` 정보 불일치 원인

1. **`_db_serial` 코멘트 OOS 전환 경위 (`CBRD-28073`)**:
   - `CBRD-28073` (커밋 `cbed1d5707`, 2026-11-25 merge) 이전에는 `NEXT VALUE` 실행 시 serial 행을 재기록하면서 `SM_MAX_COMMENT_LENGTH` (1024B, `src/object/class_object.h:156`) 길이의 코멘트를 OOS로 옮기는 부작용이 있었다.
   - `CBRD-28073`에서 `serial_update_serial_object()` (`src/query/serial.c:1651-1715`)가 `heap_attrinfo_transform_to_disk_keep_form()`을 사용하도록 수정했다.
   - 현재 `develop`에서 `_db_serial`에 1024B 코멘트를 넣고 `NEXT VALUE`와 `ALTER SERIAL`을 실행해도 `Has_oos_file=0`이고 `REC_BIGONE`도 발생하지 않는다.
2. **`_db_histogram.histogram_values` (`VARBIT`)의 `REC_BIGONE` 저장**:
   - `_db_histogram.histogram_values` (`src/object/schema_system_catalog_install.cpp:1157`, `format_varbit (1073741823)`)는 시스템 카탈로그의 유일한 `VARBIT` 컬럼이다.
   - `UPDATE STATISTICS` 실행 시 `src/optimizer/histogram/histogram_cl.cpp:274-312`와 `src/object/schema_template.c:2092-2145`가 workspace 경로(`dbt_create_object_internal`/`dbt_edit_object` + `dbt_put` + `dbt_finish_object` + `locator_flush_instance`)로 행을 갱신한다.
   - 그러나 `locator_finalize_oos_record()` (`src/transaction/locator_sr.c:6764-6794`)가 `!oid_is_system_class (class_oid)` 조건으로 모든 시스템 클래스를 OOS 전환 대상에서 제외하므로 OOS로 가지 않는다. 실제로 `default_histogram_bucket_count=1000` 설정 후 40,048B `histogram_values`를 생성하자 4KiB/16KiB 및 SA/CS 모두에서 `rec_len=40128`로 `heap_update_home()` -> `REC_BIGONE` 저장을 확인했다.
3. **`oos_trigger_threshold` 파라미터 (`CBRD-28062`)의 영향 없음**:
   - `oos_trigger_threshold` (`CBRD-28062`, 커밋 `a09a504592`)는 기본값이 0(자동 기준)이며 OOS를 끄는 기능이 없다.
   - 게다가 `heap_oos_inline_target_size(const OID *class_oid)` (`src/storage/heap_file.c:14267-14316`)는 `oid_is_system_class(class_oid)`가 참일 때 `oos_trigger_threshold`를 무시하고 자동 기준(4KiB 988B, 16KiB 4,060B)을 반환한다. 따라서 카탈로그가 OOS로 가지 않는 현상은 설정값 때문이 아니다.
4. **참고 제약**:
   - `SM_MAX_CLASS_COMMENT_LENGTH = 2048`, `SM_MAX_COMMENT_LENGTH = 1024` (`src/object/class_object.h:154-156`, `src/parser/csql_grammar.y:20243, 22523`).
   - DBA 권한이라도 `_db_histogram`, `_db_serial`, `_db_user`, `_db_class` 등 시스템 카탈로그에는 `AU_SELECT` 권한만 부여되어 직접 SQL `UPDATE`는 `ERROR: UPDATE is not authorized on ...`로 거부된다.

#### 8.3 `createdb`에서 사전 조립 `RECDES` 전송 시 처리 방식

- `oid_Cache`는 `boot_restart_server` 중 `catcls_find_and_set_cached_class_oid()` (`src/transaction/boot_sr.c:2476`)에서 채워지므로 `createdb` (`boot_initialize_server`) 중에는 `oid_is_system_class()`가 거짓을 반환한다.
- 대신 초기 부트 구간에서는 `catcls_Enable == 0`이어서 `locator_finalize_oos_record()`가 OOS 처리를 건너뛴다.
- 실제 16KiB `createdb` 계측에서 `locator_finalize_oos_record()`는 총 300회 호출되었고, 227회는 `catcls=0`으로 조기 반환(`entered=0`), 나머지 73회는 `catcls=1, is_root=0, is_sys=0`으로 진입(`entered=1`)했으나 모두 `length=80`이어서 OOS 전환이 0건이었다.
- 16KiB `createdb`는 `CUBRID_ABORT_ON_HEAP_OVF=1` 상태에서 OOS 0건, heap overflow 0건으로 통과(`rc=0`)했다. 반면 4KiB `createdb`는 `heap_Maxslotted_reclength` (3,948B)를 넘는 클래스 객체 `(0,193,1)` 갱신(`rec_len=4040..7896`) 때문에 `heap_update_home()`/`heap_update_bigone()`에서 `REC_BIGONE`이 발생했다.

#### 8.4 `REC_BIGONE` 기록 지점 및 SA / CS 도달성

`src/storage/heap_file.c`에서 heap overflow를 기록하는 호출 지점은 다음 6곳이다.

1. `heap_insert_handle_multipage_record` (`heap_ovf_insert`)
2. `heap_delete_relocation` (`heap_ovf_insert`)
3. `heap_delete_home` (`heap_ovf_insert`)
4. `heap_update_bigone` (`heap_ovf_update`)
5. `heap_update_relocation` (`heap_ovf_insert`)
6. `heap_update_home` (`heap_ovf_insert`)

| 잔존 / 예외 경로 | 상태 | SA / CS 도달 여부 및 확인 방법 |
|---|---|---|
| 시스템 클래스 (`oid_is_system_class`) 및 클래스 객체 (`OID_IS_ROOTOID`) | 현재 예외 | SA/CS 모두 도달 (`heap_update_home`, `heap_update_bigone` 실측: `_db_query_spec` 20KB, `_db_trigger` 20KB, `_db_partition` 35KB, `_db_histogram` 40KB, 클래스 객체 20KB/75KB) |
| SA 모드 `compactdb -S` (`CBRD-27924`) | 미해결 (사용자 테이블 잔존 경로) | SA에서만 도달 실측 (`heap_update_home` -> `heap_ovf_insert`, `rec_len=24056`). 동일 워크로드에서 CS `compactdb -C`는 OOS(`Oos_num_recs=2`) 저장 |
| HA 복제 적용 (`xlocator_repl_force`) | bigone 거절 예외 경로 | 소스상 예외 경로로 남아 있으며, 본 조사의 런타임 계측에서는 HA 복제를 별도 실행하지 않음 |
| 사용자 테이블 일반 경로 (SQL DML, workspace, `loaddb -S/-C`, `compactdb -C`) | 차단 완료 (OOS 전환 및 bigone 거절) | 16KiB 계측(`CUBRID_ABORT_ON_HEAP_OVF=1`)에서 `test_oos_sql_bigone` 4/4, `test_oos_sql_storage` 49/49, `test_oos_sql_serial` 3/3, `test_oos_sql_serial_rollback` 5/5, `test_oos_trigger_threshold.sh system` 모두 비카탈로그/비루트 `REC_BIGONE` 0건으로 통과 |

### 9. 관련 이슈

- `CBRD-26978`: `[OOS] [EPIC] TODO 1 - 안정화 및 결함 수정` (상위 에픽)
- `CBRD-27924`: SA `compactdb` `REC_BIGONE` 경로 해소 및 `heap_may_write_bigone` debug assert (미병합)
- `CBRD-28537`: `_db_histogram.histogram_values` OOS 적용 POC
- `CBRD-28051`: DDL fixed-part 크기 검증 (PR #8844, 미병합)
- `CBRD-28062`: `oos_trigger_threshold` 파라미터 (`a09a504592`)
- `CBRD-28073`: `_db_serial` `NEXT VALUE` 레코드 형태 유지 수정 (`cbed1d5707`)
- `CBRD-26937`, `CBRD-27259`: OOS 환경의 `REC_BIGONE` 거부 정책
