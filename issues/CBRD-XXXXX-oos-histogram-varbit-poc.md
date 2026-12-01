# [OOS] [POC] _db_histogram.histogram_values (VARBIT) OOS 저장 적용 가능성 검증

**한 줄 요약**: 시스템 카탈로그 중 유일한 `VARBIT` 대형 컬럼인 `_db_histogram.histogram_values`를 기존 heap overflow (`REC_BIGONE`) 대신 OOS로 저장할 수 있는지 POC로 검증하고, lockless snapshot 조회와 반복 통계 갱신 비용을 평가한다.

## Issue Triage

**이슈 수행 목적**: `_db_histogram.histogram_values` (`VARBIT`)를 OOS로 저장했을 때의 기능 정합성, 조회 호환성, 반복 `UPDATE STATISTICS` 비용을 POC로 검증해, TODO 1 이후 시스템 카탈로그 OOS 예외를 개별 해제할 수 있을지 결정 근거를 확보한다.

**이슈 수행 이유**: OOS vs. Heap Overflow 현황 조사(`origin/develop` `f729ca4c24`) 결과, `_db_histogram.histogram_values`는 `default_histogram_bucket_count=1000` 조건에서 약 40KB(`40,048B`, `rec_len=40128`) 레코드를 만들어 `heap_update_home()` -> `REC_BIGONE`으로 저장된다. `_db_histogram`은 `ct_Classes[]` (`src/object/transform.c:531-543`)의 `catcls_*` 우회 경로를 타지 않고 일반 workspace 경로로 기록되며 MVCC도 활성화된 카탈로그여서, 다른 핵심 카탈로그보다 OOS 적용 후보로 우선 검토할 가치가 있다.

**영향**: 현재는 `oid_is_system_class()` 일괄 제외 때문에 `_db_histogram`도 OOS를 쓰지 못한다. 반대로 예외를 성급하게 풀면 `db_get_histogram_for_optimizer()`의 lockless snapshot 조회 경로(`CBRD-28192`)나 빈번한 `UPDATE STATISTICS` 시의 OOS 레코드 생성·vacuum·WAL 비용에 문제가 생길 수 있으므로, 제품 코드 반영 전 POC 검증이 필요하다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

기준 리비전: `origin/develop` (`f729ca4c24`).

### 1. 현재 `_db_histogram` 저장 및 조회 경로

1. **스키마 정의**: `src/object/schema_system_catalog_install.cpp:1157`에 `{"histogram_values", format_varbit (1073741823)}`로 정의되어 있으며, 시스템 카탈로그 클래스 전체를 통틀어 유일한 `VARBIT` 컬럼이다.
2. **갱신 경로**: `UPDATE STATISTICS` 실행 시 `src/optimizer/histogram/histogram_cl.cpp:274-312`와 `src/object/schema_template.c:2092-2145`가 `dbt_create_object_internal`/`dbt_edit_object`, `dbt_put`, `dbt_finish_object`, `locator_flush_instance` 순서로 workspace를 통해 서버에 레코드를 플러시한다.
3. **OOS 차단 및 overflow 실측**: `src/transaction/locator_sr.c:6764-6794` (`locator_finalize_oos_record()`)는 `!oid_is_system_class (class_oid)` 조건으로 모든 시스템 클래스를 OOS 전환에서 제외한다. 또한 `src/storage/heap_file.c:15593-15599`의 `ER_HEAP_OOS_OVERPASS_MAXOBJ_SIZE` 검사도 `!oid_is_system_class(&attr_info->class_oid)`로 시스템 클래스를 면제한다. 실제로 `default_histogram_bucket_count=1000` 조건에서 `UPDATE STATISTICS`를 실행하면 4KiB/16KiB 및 SA/CS 모두에서 `rec_len=40128`로 `heap_update_home()` -> `REC_BIGONE`이 기록된다.
4. **조회 및 MVCC 특성**:
   - `_db_histogram`은 `mvcc_is_mvcc_disabled_class()` (`src/transaction/mvcc.c:631-656`)에 포함되지 않아 MVCC가 활성화되어 있다.
   - `db_get_histogram_for_optimizer()` (`src/optimizer/histogram/histogram_cl.cpp:2650`)는 `obj_find_multi_attr_catalog` (`CBRD-28192` lockless snapshot fetch)를 통해 히스토그램을 읽는다.
   - DBA라도 직접 SQL `UPDATE _db_histogram`은 `AU_SELECT` 권한 제약으로 거부된다.

### 2. POC 검증 항목

1. **선택적 OOS 전환 및 초기화 순서 확인**:
   - `_db_histogram`에 한해 `locator_finalize_oos_record()`와 `heap_attrinfo_transform_to_disk_internal()`의 시스템 클래스 제외를 해제할 때 `createdb`, `boot_restart_server`, `UPDATE STATISTICS` (SA/CS, 4KiB/16KiB)에서 OOS 파일이 정상 생성·갱신되고 `REC_BIGONE`이 0건이 되는지 확인한다.
   - `boot_restart_server` 중 `oid_Cache` 초기화 시점(`src/transaction/boot_sr.c:2476`)과의 상호작용으로 누락되거나 비일관적인 경로가 없는지 확인한다.
2. **Lockless Snapshot 조회 및 MVCC/Vacuum 정합성**:
   - `db_get_histogram_for_optimizer()` (`obj_find_multi_attr_catalog`, `CBRD-28192`)가 OOS로 저장된 `histogram_values`를 정확히 Expand해 읽는지 확인한다.
   - 반복적인 `UPDATE STATISTICS`와 동시 질의 컴파일이 겹칠 때 MVCC 스냅샷 조회 및 vacuum의 OOS 레코드 회수(`RVOOS_DELETE` / postpone reclaim)와 충돌이 없는지 검증한다.
3. **반복 통계 갱신 비용(churn) 비교**:
   - 다수 테이블·대형 버킷(`default_histogram_bucket_count=1000` 등)을 대상으로 `UPDATE STATISTICS`를 반복 실행해, 기존 `REC_BIGONE` 대비 실행 시간, WAL 생성량, OOS 페이지 증가량 및 공간 회수 거동을 정량 비교한다.
4. **레코드 크기 경계 및 기존 정책과의 정합성**:
   - `_db_histogram`의 고정부 및 인라인 크기가 4KiB (`heap_Maxslotted_reclength = 3,948B`)와 16KiB (`16,236B`) 제한 안에서 안전하게 OOS로 분리되는지 확인한다.
   - `heap_oos_inline_target_size()` (`CBRD-28062`, 시스템 클래스 자동 기준) 및 `CBRD-27924`의 `heap_may_write_bigone` debug assert 전제와 어긋나지 않는지 점검한다.

## Options for Analysis

- **옵션 A (현행 유지 — `_db_histogram` `REC_BIGONE` 예외 유지)**: 시스템 클래스 전체를 OOS 대상에서 계속 제외한다. 구현 위험은 없지만 대용량 히스토그램에서 `REC_BIGONE` 경로가 상시 남으며, 시스템 카탈로그의 OOS 통합 여부를 확인할 기회가 사라진다.
- **옵션 B (`_db_histogram` 선택적 OOS Opt-in 검증 후 판단)**: POC 브랜치에서 `_db_histogram`만 선택적으로 OOS를 허용해 lockless 조회 정합성과 반복 `UPDATE STATISTICS` 비용을 실측한 뒤, 본선 반영 여부를 별도 판단한다.

### 관련 이슈

- `CBRD-26978`: `[OOS] [EPIC] TODO 1 - 안정화 및 결함 수정` (상위 에픽)
- OOS vs. Heap Overflow (`REC_BIGONE`) 저장 경로 현황 조사 (함께 생성하는 Survey 서브태스크와 `Relates` 연결 대상)
- `CBRD-28192`: `_db_histogram` lockless snapshot 조회 (`obj_find_multi_attr_catalog`)
- `CBRD-28062`: `oos_trigger_threshold` 파라미터
- `CBRD-27924`: SA `compactdb` `REC_BIGONE` 경로 해소 및 `heap_may_write_bigone` debug assert
