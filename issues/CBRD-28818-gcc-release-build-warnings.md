# [BUILD] GCC 8, 11, 14에서 `-Werror` 경고 때문에 Release 빌드가 실패한다

**한 줄 요약**: develop의 Release 빌드는 경고를 오류로 처리(`-Werror`)하는데, GCC 11.5와 14.2에서는 엔진과 단위 테스트의 여러 경고 때문에 빌드가 멈추고 GCC 8.5에서는 OOS 단위 테스트 3개가 컴파일되지 않는다. 처음에는 `or_pack_hfid()` 와 OOS 단위 테스트의 경고 두 가지만 다뤘으나, 전체 빌드에서 확인한 실패를 모두 고치도록 범위를 넓힌다.

## Issue Triage

**이슈 수행 목적**: GCC 11.5와 14.2에서 단위 테스트를 포함한 전체 Release 빌드가 끝까지 통과하고, GCC 8.5에서 OOS 단위 테스트가 컴파일되게 한다.

**이슈 수행 이유**:

- develop `ef1c2b9b92` 를 GCC 11.5로 전체 Release 빌드하면(`UNIT_TESTS=ON`) 오브젝트 43개가 컴파일에 실패한다. 처음 보고한 두 파일만 고쳐서는 빌드가 끝나지 않는다.
- 대부분은 오탐이지만 실제 결함도 섞여 있다. 유효한 호스트가 없을 때 버퍼 앞을 읽는 코드, 2048바이트 버퍼에 최대 4095바이트 이름을 쓰는 코드가 있다.

**영향**: GCC 11 이상이 기본인 RHEL 9 계열에서 개발자가 Release 빌드를 만들지 못한다. gha-ci 빌드 단계는 단위 테스트를 컴파일하지 않으므로 GCC 8의 단위 테스트 실패는 공식 CI에 드러나지 않는다. CBRD-28798이 반영되면 드러날 수 있다.

**이슈 수행 방안**: 확인된 실패를 모두 고친다(2026-12-22 담당자 결정). 엔진과 단위 테스트는 경고 억제 플래그를 추가하지 않고 코드를 고친다. 번들 oneTBB는 자체 `-Werror` 를 끈다. 억제 플래그 제거와 GCC 16, Clang 대응은 CBRD-29049에서 다룬다. GCC 11 Release 빌드는 bison 3.0.5를 기준으로 하고, bison 3.7.4에서 나는 실패는 후속 작업으로 남긴다(2026-12-23 담당자 결정).

---

## Description

### 컴파일러별 빌드 실패

기준 커밋은 develop `ef1c2b9b92` 이고, `RelWithDebInfo` 와 `UNIT_TESTS=ON` 을 썼다.

| 컴파일러 | 확인 방법 | 실패 |
|---|---|---|
| GCC 11.5 | 전체 빌드 | 오브젝트 43개. 처음 보고한 파일 외에 엔진 소스 13개와 Catch2 기반 단위 테스트 |
| GCC 14.2 | 전체 빌드 | GCC 11.5의 실패에 더해 `calloc()` 인자 순서, enum과 int 불일치 등. 번들 oneTBB도 GCC 14.2로 빌드하면 파일 4개가 `-Wstringop-overflow` 오류로 실패한다 |
| GCC 8.5 | OOS 단위 테스트 오브젝트 48개 컴파일 | `test_oos_sql_visible_version.cpp`, `test_oos_sql_ownership.cpp`, `test_oos_vacuum_retry_schedule.cpp` |

GCC 14.2에만 있는 실패는 GCC 11.5의 실패를 고치던 중에 확인했다.

### bison 버전 조건과 제외 범위

GCC 11.5 Release 빌드에는 bison 3.0.5가 필요하다. `docs/install_build_requirements.md` 가 안내하는 버전이다. CMake는 3.0.0 이상이면 모두 받아들이므로 다른 버전을 써도 미리 알려 주지 않는다.

RHEL 9 기본 bison 3.7.4를 쓰면 생성된 `csql_grammar.c` 의 `yyresolveLocations()` 에서 빌드가 멈춘다. 배열을 채운 뒤에 읽으므로 오탐이다.

```text
csql_grammar.c:441:53: error: 'yyrhsloc' may be used uninitialized [-Werror=maybe-uninitialized]
```

develop `637375a93c` 와 PR #9436의 head `f7e87e51d0` 에서 `csql_grammar.c` 만 Release 플래그로 컴파일한 결과는 같다.

| bison | GCC 11.5 | GCC 14.2 |
|---|---|---|
| 3.0.5 | 통과 | 통과 |
| 3.7.4 | 실패 | 통과 |

이 실패는 이 이슈에서 고치지 않고 후속 작업으로 남긴다. CBRD-29049의 완료 조건에 RHEL 9 기본 컴파일러인 GCC 11.5의 `-Werror` Release 빌드 통과가 있어 그 범위에 해당한다. 다만 그 이슈에는 bison이나 `csql_grammar.c` 가 적혀 있지 않으므로, 범위에 넣을지 확인해야 한다.

### 실제 결함

| 위치 | 문제 |
|---|---|
| `src/base/databases_file.c` `cfg_create_host_list()` | 유효한 호스트가 없으면 버퍼 바로 앞 1바이트를 읽는다 |
| `src/broker/broker_admin_pub.c` `admin_getid_cmd()` | 2048바이트 버퍼에 최대 4095바이트 이름을 쓴다 |
| `src/executables/util_service.c` `process_pl()` | 메모리 할당 실패를 확인하지 않고 복사한다 |
| `src/storage/heap_file.c` 삽입, 삭제, 갱신 | 함수가 끝난 뒤에도 context에 지역 변수 주소가 남는다. 이후에 읽는 코드는 없다 |
| `unit_tests/memory_alloc/test_extensible_array.cpp` | `new[]` 로 잡은 메모리를 `delete` 로 해제한다 |

이 결함은 컴파일러 경고와 코드로 확인했으며, 실행 중 오류로 재현하지는 않았다.

### 오탐과 컴파일러 한계

- `src/base/porting.h` 의 `strncpy_bufsize`, `strncpy_size`: 끝에 0을 쓰는데도 GCC 11 이상이 `-Wstringop-truncation` 을 낸다. 두 매크로는 116곳에서 쓰인다.
- Catch2 2.11.3: glibc 2.34 이상에서 `SIGSTKSZ` 가 상수가 아니어서 신호 처리 코드가 컴파일되지 않는다.
- 번들 oneTBB v2021.11.0: `TBB_STRICT` 기본값이 `-Werror` 를 붙여, GCC 13 이상의 오탐 하나로 빌드가 멈춘다. CBRD-25839에 등록된 문제다.
- 그 밖에 초기화 여부, 버퍼 크기, 배열 크기를 컴파일러가 알 수 없어 나는 경고가 있다.

### 경고 1: or_pack_hfid 호출부의 -Wmaybe-uninitialized

`src/object/object_representation.c`의 `or_pack_hfid()`는 `ptr`이 가리키는 버퍼에 HFID를 쓰고 다음 쓰기 위치를 돌려준다. 즉 `ptr`은 출력 버퍼다. 그런데 함수 선언은 다음과 같다.

```c
/* src/base/object_representation.h:1204 */
extern char *or_pack_hfid (const char *ptr, const HFID * hfid);
```

구현부에서는 `/* kludge, need to have all of these accept and return const args */` 주석과 함께 `(char *) ptr`로 const를 벗긴다. 이 선언은 저장소 이력이 시작되는 2014년부터 바뀌지 않았다.

GCC 11은 const 포인터 인자를 읽기 전용 접근으로 해석한다. 호출부는 요청 버퍼를 스택에 잡고 곧바로 첫 필드를 채운다.

```c
OR_ALIGNED_BUF (OR_HFID_SIZE + OR_OID_SIZE + OR_INT_SIZE) a_request;
char *request;
...
request = OR_ALIGNED_BUF_START (a_request);
...
ptr = or_pack_hfid (request, hfid);
```

GCC는 아직 아무것도 쓰지 않은 `a_request`를 `or_pack_hfid()`가 읽는다고 판단해 `-Wmaybe-uninitialized`를 낸다. 경고 메시지에 붙는 `by argument 1 of type 'const char*'` 노트가 이 판단의 근거를 보여 준다.

CS 모드(`cubridcs`)로 컴파일되는 `src/communication/network_interface_cl.c`에서, Debug 빌드(`-O0`)는 다음 6개 함수에서 경고를 낸다.

| 함수 | 위치 |
|---|---|
| `heap_create` | `network_interface_cl.c:1698` |
| `heap_destroy_newly_created` | `network_interface_cl.c:1798` |
| `heap_get_class_num_objects_pages` | `network_interface_cl.c:1850` |
| `heap_has_instance` | `network_interface_cl.c:1904` |
| `heap_reclaim_addresses` | `network_interface_cl.c:1953` |
| `lob_remove_dir` | `network_interface_cl.c:12966` |

같은 컴파일 명령에서 `-O0`을 `-O2 -DNDEBUG -Werror`로 바꾸면 다음 3건이 추가되어 9건이 되고, 컴파일이 실패한다(종료 코드 1).

| 함수 | 위치 | 비고 |
|---|---|---|
| `locator_fetch_all` | `network_interface_cl.c:445` | 스택 버퍼 `a_request` |
| `lob_create_dir` | `network_interface_cl.c:12913` | `request`, `request_local` 2건. 버퍼를 `malloc` 또는 스택에서 고르는 경로 |

```text
../src/communication/network_interface_cl.c:1698:22: error: 'a_request' may be used uninitialized [-Werror=maybe-uninitialized]
 1698 |   ptr = or_pack_hfid (request, hfid);
../src/base/object_representation.h:1204:14: note: by argument 1 of type 'const char*' to 'char* or_pack_hfid(const char*, const HFID*)' declared here
```

첫 인자를 `const char *`로 받는 pack 함수는 `or_pack_log_lsa()`도 있다. 그러나 그 호출부인 `src/api/cubrid_log.c`는 GCC 11.5에서 `-O0`, `-O2` 모두 경고가 나지 않았다. `network_interface_cl.c`에는 `or_pack_hfid (request, ...)` 호출이 10곳 있는데, `-O0`에서는 그중 6곳만 경고가 난다. 나머지 호출에서 경고가 나지 않는 이유는 확인하지 않았다.

### 경고 2: OOS 단위 테스트의 -Wsign-compare

```text
../unit_tests/oos/sql/test_oos_sql_visible_version.cpp: In member function 'virtual void OosSqlVisibleVersion_ClientFetchRetryAreaLeavesRoomForObjectDescriptor_Test::TestBody()':
../unit_tests/oos/sql/test_oos_sql_visible_version.cpp:567:73: warning: comparison of integer expressions of different signedness: 'long unsigned int' and 'const int' [-Wsign-compare]
  567 |   for (int attempt = 0; attempt < 4 && DB_ALIGN (length, MAX_ALIGNMENT) != target; attempt++)
```

`DB_ALIGN`(`src/base/memory_alloc.h`)은 `(((offset) + (align) - 1) & ~((align) - 1))`로 정의된 매크로다. `MAX_ALIGNMENT`(`DOUBLE_ALIGNMENT`)의 타입 때문에 결과가 `unsigned long`이 되고, 이것을 `int` 타입의 `target`과 비교한다. 같은 컴파일 명령에 `-O2 -DNDEBUG -Werror`를 적용하면 `-Werror=sign-compare` 오류로 컴파일이 실패한다(종료 코드 1). 이 파일은 `UNIT_TESTS` 또는 `UNIT_TEST_OOS` CMake 옵션을 켰을 때만 빌드된다.

### 재현 환경과 방법

- 환경: RHEL 9 계열, `gcc (GCC) 11.5.0 20240719 (Red Hat 11.5.0-5)`, develop `6d83da97f72bb59232e0db105e5f5410a8e1150e`

GCC 11 이상이 기본 컴파일러인 환경에서 Debug 빌드를 하면 두 경고가 출력된다. 단위 테스트 경고를 보려면 `UNIT_TEST_OOS`를 켠다.

```sh
cmake --preset debug -DUNIT_TEST_OOS=ON
cmake --build --preset debug 2>&1 | grep -E -A3 "may be used uninitialized|Wsign-compare"
```

`-O2 -Werror` 결과는 Debug 빌드의 `compile_commands.json`에 있는 해당 파일의 컴파일 명령에서 `-O0`만 `-O2 -DNDEBUG -Werror`로 바꾸어 얻었다. 이 두 경고는 이슈를 등록할 때 이 방법으로 확인했고, 전체 빌드 결과는 위 "컴파일러별 빌드 실패"에 있다.

## Related Issues

- CBRD-28068: GCC 11.5 최적화 빌드에서 파티션 키 반환 코드로 컴파일 실패(해결됨). GCC 11 이상 Release 빌드를 막던 경고 오류를 고친 이슈다.
- CBRD-28550: OOS 단위 테스트 `test_oos_sql_visible_version.cpp`의 경고 코드를 추가한 이슈다.
- CBRD-28798: gha-ci 빌드 단계에서 unit_tests를 함께 컴파일하자는 제안 이슈. 반영되면 단위 테스트 경고가 공식 CI에도 영향을 줄 수 있다.

- CBRD-25839: GCC 13 이상에서 번들 oneTBB 빌드가 실패하는 문제. 이 이슈에서 `TBB_STRICT` 를 끄면 함께 해결된다.

- CBRD-29049: 불필요한 경고 억제 제거와 최신 GCC, Clang 빌드 정비. 고신호 경고 정리 범위가 이 이슈와 겹친다. bison 3.7.4와 GCC 11.5 조합의 실패를 넘길 후속 이슈 후보다. 상위 이슈 CBRD-28961의 PoC(CUBRID/cubrid PR #9266)는 이 이슈가 먼저 반영되면 rebase해야 한다.

- CBRD-29089: 단위 테스트 `test_oos_vacuum_server` 의 실패를 다룬다. 이 이슈의 범위가 아니다.

## Acceptance Criteria

- bison 3.0.5를 쓰고 GCC 11.5와 14.2에서 `UNIT_TESTS=ON` 으로 번들 라이브러리까지 전체 Release 빌드를 하면 오류 없이 끝나고, 엔진과 단위 테스트에서 컴파일 경고가 나지 않는다.

- GCC 8.5의 Release 플래그로 OOS 단위 테스트가 모두 컴파일된다.

- 엔진과 단위 테스트에 경고 억제 플래그를 새로 추가하지 않는다.

- 디스크, 로그, 클라이언트-서버 통신 형식과 기존 단위 테스트의 검증 의미는 바뀌지 않는다.

- 이 변경 때문에 새로 실패하는 단위 테스트와 회귀 테스트가 없다.
