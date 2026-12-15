# [BUILD/ENGINE] 최신 GCC(16.2) 및 Clang(22.1) 전수조사에서 드러난 실제 정적 결함 및 미정의 동작을 수정한다

**한 줄 요약**: CBRD-28818 대응 과정에서 최신 Fedora 44(GCC 16.2.1, Clang 22.1.8, glibc 2.43) 환경으로 develop 전체를 Release(`-Werror`) 및 단위 테스트 빌드로 전수조사한 결과, 8건의 실제 코드 결함(미초기화 읽기, 댕글링 포인터, OOB 읽기, 메모리 해제 불일치, 함수 반환 타입 불일치, 비정렬 원자적 로드, 버퍼 오버플로우 가능성)과 glibc 2.43 C23 `strstr` 상수성 오류 1건을 확인하여 이를 수정한다.

## Issue Triage

**이슈 수행 목적**: 최신 컴파일러의 정적 진단이 실제 런타임 오작동이나 메모리 안전성 결함으로 지적한 9개 지점을 수정해, 엔진과 단위 테스트의 잠재적 버그를 제거하고 최신 리눅스 배포판에서의 컴파일 실패를 해소한다.

**이슈 수행 이유**: 공식 CI는 CentOS 6.10 / Rocky 8 기반 GCC 8.3.1에서 단위 테스트 없이 빌드하므로 아래 결함들이 CI에서 걸러지지 않는다. develop(`0290589d4d`)을 `-DCMAKE_BUILD_TYPE=RelWithDebInfo -DUNIT_TESTS=ON`으로 전수 컴파일해 소스를 대조한 결과, 단순 경고가 아닌 실제 버그 또는 표준 위반으로 확인된 항목을 별도 결함 이슈로 분리했다.

**영향**:
- `src/base/error_context.cpp:211`: 생성자 초기화 리스트 순서상 `m_base_level (m_logging)`가 아직 초기화되지 않은 `m_logging`을 읽어 초기 로그 레벨이 쓰레기 값으로 설정될 수 있다.
- `src/storage/heap_file.c:33188`: `heap_delete_logical()`이 지역 변수 `time_track`의 주소를 `context->time_track`에 저장한 뒤 반환 경로(조기 오류 반환 포함)에서 해제하지 않아 호출자 컨텍스트에 댕글링 포인터가 남는다.
- `src/base/databases_file.c:1528`: 공백이나 구분자만 포함된 호스트 목록처럼 유효 호스트가 0개이고 로컬 호스트도 비어 있으면, `host_ptr == full_host_list` 상태에서 `host_ptr--` 후 `*host_ptr`(`full_host_list[-1]`) 경계 밖 읽기가 발생할 수 있다.
- `unit_tests/memory_alloc/test_extensible_array.cpp:115`: `new char [append_size]`로 할당한 배열을 `delete str;`로 해제하는 미정의 동작이 있다(GCC 16·Clang 22 공통 오류).
- `src/compat/dbtype_function.h:324` vs `src/compat/dbtype_function.i:757`: `db_get_string_codeset()` 선언 반환 타입(`int`)과 인라인 정의 반환 타입(`INTL_CODESET`)이 불일치한다.
- `src/query/xasl_cache.c:586, 591`: `xcache_stat_get()`이 `(INT64 *) ((char *) &xcache_Global.stats + offset)`에 `__atomic_load_n`을 호출해 Clang에서 1바이트 정적 정렬 기반 비정렬 원자적 연산 경고를 낸다.
- `src/broker/broker_admin_pub.c:1767, 1770`, `src/object/transform.c:711`: 최대 `4095`바이트 가능 문자열을 고정 크기 버퍼에 크기 제한 없는 `sprintf`로 복사해 설정값·이름 길이에 따라 버퍼 오버플로우가 발생할 수 있다.
- `src/parser/csql_lexer.l:1808-1828` (생성 `csql_lexer.c:8636`): glibc 2.43의 C23 `const`-보존 `strstr` 매크로가 `const char *` 입력에 `const char *`를 반환해 `char *end_ptr = strstr(...)`가 GCC 16과 Clang 22 모두에서 컴파일 실패한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 확인된 결함 목록 (develop `0290589d4d` 기준)

| # | 위치 | 컴파일러 / 진단 | 확인된 원인 |
|---|---|---|---|
| 1 | `src/base/error_context.cpp:210-215` | GCC 16 `-Werror=maybe-uninitialized` | `context::context()` 초기화 리스트에서 `m_base_level (m_logging)`가 선언 순서상 뒤인 `m_logging`보다 먼저 평가됨 |
| 2 | `src/storage/heap_file.c:33171-33202` | GCC 16 `-Werror=dangling-pointer=` | `heap_delete_logical()`의 `context->time_track = &time_track;` 설정 후 반환 전 NULL 초기화 누락 |
| 3 | `src/base/databases_file.c:1465-1538` | GCC 16 `-Werror=maybe-uninitialized` | `host_count == 0`인 경로에서도 line 1527의 `host_ptr--` 및 line 1528 역참조를 먼저 수행함 |
| 4 | `unit_tests/memory_alloc/test_extensible_array.cpp:100, 115` | GCC 16, Clang 22 `-Werror=mismatched-new-delete` | `new char [append_size]`를 `delete str`로 해제 (`delete[] str` 필요) |
| 5 | `src/compat/dbtype_function.h:324`, `src/compat/dbtype_function.i:58, 757` | GCC 16 `-Werror=enum-int-mismatch` | 헤더 `extern int` vs `.i` `STATIC_INLINE INTL_CODESET` 불일치 |
| 6 | `src/query/xasl_cache.c:583-594` | Clang 22 `-Werror,-Watomic-alignment` | `(char *) ... + offset` 포인터 캐스트로 `__atomic_load_n`에 8바이트 정렬 정보 손실 |
| 7 | `src/broker/broker_admin_pub.c:1765-1773` | GCC 16 `-Werror=format-overflow=` | `buf`에 `shard_key_library_name`/`shard_key_function_name`을 `sprintf`로 무제한 출력 |
| 8 | `src/object/transform.c:702-711` | GCC 16 `-Werror=format-overflow=` | `sprintf(name_buf, "%s_ai_%s", dot + 1, attr_name)`에 버퍼 경계 미전달 (`snprintf` 전환 권장) |
| 9 | `src/parser/csql_lexer.l:1808-1828` | GCC 16 `-Werror=discarded-qualifiers`, Clang 22 `-Werror,-Wincompatible-pointer-types-discards-qualifiers` | `-x c`로 컴파일되는 생성 `csql_lexer.c`가 glibc 2.43에서 `const char *`를 반환하는 `strstr()` 결과를 `char *`에 대입 |

### 재현 환경과 방법

- 기준 커밋: `0290589d4d` (`CUBRID/cubrid` `develop`)
- 환경: Fedora 44, glibc 2.43, GCC 16.2.1, Clang 22.1.8
- 구성:

```sh
cmake -S . -B build_rel -G Ninja \
  -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DWITH_CCI=true -DSUPPORT_XA=true -DUNIT_TESTS=ON
ninja -C build_rel -k 0
```

*(참고: Fedora 44에서는 3rdparty `libtbb`/`libedit` 및 `Catch2 v2.11.3`의 별도 호환성 이슈도 함께 존재하며, 해당 빌드 인프라·레거시 경고 정리는 후속 리팩터링 이슈에서 별도로 다룬다.)*

### Acceptance Criteria

- 위 9개 지점이 기능 회귀 없이 수정되고, GCC 16.2 / Clang 22.1의 `-O2 -DNDEBUG -Werror` 조건에서 해당 오류가 재발하지 않는다.
- 공식 CI 환경(GCC 8.3.1) 및 기존 단위 테스트·회귀 테스트가 정상 통과한다.

## Related Issues

- CBRD-28818: `or_pack_hfid` 및 OOS 단위 테스트 Release 빌드 실패 수정 (이 전수조사의 계기)
- CBRD-28868: 이벤트 로그 기록 시 `snprintf` 크기 오류 수정 (`trace_event_log.c`/`cubrid_log.c`/`master_heartbeat.c` 대상으로 본 이슈의 `broker_admin_pub.c`·`transform.c`와는 별개 범위)
- CBRD-28798: gha-ci build 단계에서 `unit_tests` 컴파일 유지 검토
- CBRD-28068: GCC 11.5 최적화 빌드 파티션 키 반환 오류 수정
- CBRD-26726: Clang 빌드가 드러낸 결함 수정
