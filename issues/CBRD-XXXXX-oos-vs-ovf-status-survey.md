# [OOS] [Survey] OOS vs. Heap Overflow (REC_BIGONE) 저장 경로 현황 조사

**한 줄 요약**: `origin/develop` (`f729ca4c24`) 기준으로 시스템 카탈로그, `rootclass`, `createdb`, SA/CS 모드 사용자 테이블 경로에서 OOS와 기존 heap overflow (`REC_BIGONE`)가 어떻게 분기되는지 소스와 런타임 계측으로 조사한 결과를 정리한다.

## Issue Triage

**이슈 수행 목적**: OOS 병합 이후 `origin/develop`에 남아 있는 heap overflow (`REC_BIGONE`) 저장 경로와 시스템 카탈로그/`rootclass` 예외 처리 현황을 단일 현황표로 정리해, 잔존 예외 제거 및 후속 개선의 기준 자료로 삼는다.

**이슈 수행 이유**: 과거 `_db_serial` 코멘트가 OOS로 들어가던 버그 리포트(`CBRD-28073` 수정 전)와 `_db_histogram.histogram_values` (`VARBIT`)가 OOS로 가지 않는다는 문의가 서로 엇갈려 보였다. 또한 `rootclass` 특수 처리, `createdb` 시 사전 조립 `RECDES` 처리, SA/CS 모드에서 `REC_BIGONE` 경로 차단 여부를 코드와 실제 실행으로 한 번에 확인할 필요가 있었다.

**영향**: 시스템 카탈로그와 `rootclass`는 의도적으로 OOS 대상에서 제외되어 있으며(`REC_BIGONE` 유지), 사용자 테이블 영역에서는 SA 모드 `compactdb -S` 경로(`CBRD-27924`)가 유일하게 `REC_BIGONE`을 생성하는 잔존 경로로 확인되었다. 현황이 명확해진 만큼 남아 있는 `CBRD-27924` 해소와 `_db_histogram` OOS 적용 가능성 POC 같은 후속 작업을 범위 혼선 없이 진행할 수 있다.

**이슈 수행 방안**: `origin/develop` (`f729ca4c24`) 소스 분석과 `debug_gcc` 임시 런타임 계측(SA/CS, 4KiB/16KiB, `CUBRID_ABORT_ON_HEAP_OVF=1`)으로 조사를 완료했다. 코드 수정 범위는 `CBRD-27924`와 연관 POC 서브태스크에서 개별적으로 다룬다.

---

## AI-Generated Context

## Description

기준 리비전: `origin/develop` (`f729ca4c24`, `debug_gcc` 빌드).

### 1. 저장 경로별 OOS vs. Heap Overflow (`REC_BIGONE`) 현황표

| 대상 / 경로 | 실제 저장 방식 | 제어 지점 (소스 근거) | 비고 |
|---|---|---|---|
| System Catalog B-tree/Hash/Heap 메타데이터 (`FILE_CATALOG`) | `PAGE_CATALOG` (`is_overflow_page`) | `src/storage/system_catalog.c` | OOS 및 `FILE_MULTIPAGE_OBJECT_HEAP`와 완전히 분리됨 |
| 핵심 11개 카탈로그 (`ct_Classes[]`: `_db_class`, `_db_attribute`, `_db_domain`, `_db_method`, `_db_methsig`, `_db_metharg`, `_db_methfile`, `_db_query_spec`, `_db_index`, `_db_index_key`, `_db_partition`) | 인라인 또는 `REC_BIGONE` (`FILE_MULTIPAGE_OBJECT_HEAP`) | `src/object/transform.c:531-543`, `src/storage/catalog_class.c:3938, 3955, 4268, 4285, 4531, 4545` | `catcls_put_or_value_into_record()`가 `heap_insert_logical()`/`heap_update_logical()`을 직접 호출해 OOS 변환 경로를 우회함 |
| `rootclass` (`OID_IS_ROOTOID(class_oid)`) | 인라인 또는 `REC_BIGONE` | `src/transaction/locator_sr.c:6764-6794, 9644-9648`, `src/storage/heap_oos.cpp:57-62`, `src/transaction/mvcc.c:631-656` | OOS 전환/검증/오류정리 대상에서 제외되며 MVCC도 비활성. 4KiB `createdb`, 20KB 뷰, 250컬럼 테이블, 1000B 코멘트 다중 컬럼에서 `REC_BIGONE` 생성 |
| 기타 캐시 시스템 클래스 (`_db_trigger`, `_db_partition`, `_db_histogram`, `_db_serial`, `_db_stored_procedure`, `_db_ha_apply_info`, `_db_collation`, `_db_user` 등) | 인라인 또는 `REC_BIGONE` | `src/storage/oid.c:87-117, 386-391`, `src/transaction/locator_sr.c:6764-6794`, `src/storage/heap_file.c:15593-15599` | `oid_is_system_class()`가 참이므로 `locator_finalize_oos_record()`에서 OOS 전환이 차단되고, `ER_HEAP_OOS_OVERPASS_MAXOBJ_SIZE` 거절에서도 제외됨 |
| 사용자 테이블 — SQL DML / Workspace (`insert_execution_mode=0`) / `loaddb -S` / `loaddb -C` / `compactdb -C` | OOS (`REC_BIGONE` 불가) | `src/transaction/locator_sr.c:6764-6794`, `src/storage/heap_file.c:15593-15599` | 16KiB에서 6KB 데이터는 OOS 저장, 17.5KB `BIT(140000)` 단일 인라인 레코드는 `ER_HEAP_OOS_OVERPASS_MAXOBJ_SIZE`로 거절 |
| 사용자 테이블 — `compactdb -S` (SA 모드) | `REC_BIGONE` 잔존 (`CBRD-27924`) | `src/storage/heap_file.c` (`heap_update_home` -> `heap_ovf_insert`) | `gap_rows` (3KB `BIT VARYING` + lazy ADD COLUMN 21KB default)에서 `rec_len=24056`으로 `REC_BIGONE` 기록 실측 (`ABORT_ON_HEAP_OVF=1` 시 `SIGABRT`) |

### 2. `_db_serial` vs. `_db_histogram` 정보 불일치 원인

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

### 3. `createdb`에서 사전 조립 `RECDES` 전송 시 처리 방식

- `oid_Cache`는 `boot_restart_server` 중 `catcls_find_and_set_cached_class_oid()` (`src/transaction/boot_sr.c:2476`)에서 채워지므로 `createdb` (`boot_initialize_server`) 중에는 `oid_is_system_class()`가 거짓을 반환한다.
- 대신 초기 부트 구간에서는 `catcls_Enable == 0`이어서 `locator_finalize_oos_record()`가 OOS 처리를 건너뛴다.
- 실제 16KiB `createdb` 계측에서 `locator_finalize_oos_record()`는 총 300회 호출되었고, 227회는 `catcls=0`으로 조기 반환(`entered=0`), 나머지 73회는 `catcls=1, is_root=0, is_sys=0`으로 진입(`entered=1`)했으나 모두 `length=80`이어서 OOS 전환이 0건이었다.
- 16KiB `createdb`는 `CUBRID_ABORT_ON_HEAP_OVF=1` 상태에서 OOS 0건, heap overflow 0건으로 통과(`rc=0`)했다. 반면 4KiB `createdb`는 `heap_Maxslotted_reclength` (3,948B)를 넘는 `rootclass` `(0,193,1)` 갱신(`rec_len=4040..7896`) 때문에 `heap_update_home()`/`heap_update_bigone()`에서 `REC_BIGONE`이 발생했다.

### 4. `REC_BIGONE` 허용 결정사항 및 SA / CS 호출 지점 도달성

`src/storage/heap_file.c`에서 heap overflow를 기록하는 호출 지점은 다음 6곳이다.
1. `heap_insert_handle_multipage_record` (`heap_ovf_insert`)
2. `heap_delete_relocation` (`heap_ovf_insert`)
3. `heap_delete_home` (`heap_ovf_insert`)
4. `heap_update_bigone` (`heap_ovf_update`)
5. `heap_update_relocation` (`heap_ovf_insert`)
6. `heap_update_home` (`heap_ovf_insert`)

| 잔존 / 예외 경로 | 상태 | SA / CS 도달 여부 및 확인 방법 |
|---|---|---|
| 시스템 클래스 (`oid_is_system_class`) 및 `rootclass` (`OID_IS_ROOTOID`) | 의도된 예외 유지 | SA/CS 모두 도달 (`heap_update_home`, `heap_update_bigone` 실측: `_db_query_spec` 20KB, `_db_trigger` 20KB, `_db_partition` 35KB, `_db_histogram` 40KB, `rootclass` 20KB/75KB) |
| SA 모드 `compactdb -S` (`CBRD-27924`) | 미해결 (사용자 테이블 잔존 경로) | SA에서만 도달 실측 (`heap_update_home` -> `heap_ovf_insert`, `rec_len=24056`). 동일 워크로드에서 CS `compactdb -C`는 OOS(`Oos_num_recs=2`) 저장 |
| HA 복제 적용 (`xlocator_repl_force`) | OOS bigone 거절 예외 경로 | 소스상 bigone 예외 경로로 남아 있으며, 본 조사의 런타임 계측에서는 HA 복제를 별도 실행하지 않음 |
| 사용자 테이블 일반 경로 (SQL DML, workspace, `loaddb -S/-C`, `compactdb -C`) | 차단 완료 (OOS 전환 및 bigone 거절) | 16KiB 계측(`CUBRID_ABORT_ON_HEAP_OVF=1`)에서 `test_oos_sql_bigone` 4/4, `test_oos_sql_storage` 49/49, `test_oos_sql_serial` 3/3, `test_oos_sql_serial_rollback` 5/5, `test_oos_trigger_threshold.sh system` 모두 비카탈로그/비루트 `REC_BIGONE` 0건으로 통과 |

### 5. 참고 및 후속 연계 이슈

- `CBRD-26978`: `[OOS] [EPIC] TODO 1 - 안정화 및 결함 수정` (상위 에픽)
- `CBRD-27924`: SA `compactdb` `REC_BIGONE` 경로 해소 및 `heap_may_write_bigone` debug assert (미병합)
- `CBRD-28051`: DDL fixed-part 크기 검증 (PR #8844, 미병합)
- `CBRD-28062`: `oos_trigger_threshold` 파라미터 (`a09a504592`)
- `CBRD-28073`: `_db_serial` `NEXT VALUE` 레코드 형태 유지 수정 (`cbed1d5707`)
- `CBRD-26937`, `CBRD-27259`: OOS 환경의 `REC_BIGONE` 거부 정책
