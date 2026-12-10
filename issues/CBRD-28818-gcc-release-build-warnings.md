# [BUILD] or_pack_hfid 호출부의 -Wmaybe-uninitialized 경고와 OOS 단위 테스트의 -Wsign-compare 경고 때문에 Release 빌드가 실패한다

**한 줄 요약**: develop을 GCC 11.5로 빌드하면 두 가지 경고가 나고, `-Werror`가 켜지는 Release 빌드에서는 둘 다 컴파일 오류가 된다. 하나는 `or_pack_hfid()`가 출력 버퍼를 `const char *`로 받아서 `network_interface_cl.c`의 호출부에서 나는 `-Wmaybe-uninitialized`이다. 다른 하나는 OOS 단위 테스트 `test_oos_sql_visible_version.cpp`의 부호 비교에서 나는 `-Wsign-compare`이다. 이 이슈는 두 경고를 없애는 것을 다룬다.

## Issue Triage

**이슈 수행 목적**: develop을 GCC 11 이상으로 빌드할 때 아래 두 경고가 나지 않게 한다. 그러면 Debug 빌드 출력에서 이 경고들이 사라지고, Release(`-Werror`) 빌드가 이 경고들 때문에 실패하지 않는다.

- `network_interface_cl.c`의 `or_pack_hfid()` 호출부에서 나는 `-Wmaybe-uninitialized` 경고
- `unit_tests/oos/sql/test_oos_sql_visible_version.cpp:567`에서 나는 `-Wsign-compare` 경고

**이슈 수행 이유**:

- `or_pack_hfid()`는 버퍼에 HFID를 기록하는 함수인데 첫 인자를 `const char *ptr`로 선언한다. GCC 11부터는 초기화되지 않은 메모리를 const 포인터 인자로 넘기면 함수가 그 메모리를 읽는다고 보고 경고한다. 그래서 스택에 잡은 요청 버퍼를 처음 채우는 호출마다 경고가 난다. 이 경고는 오탐이다. 초기화되지 않은 값을 실제로 읽지는 않는다.
- OOS 단위 테스트는 `DB_ALIGN (length, MAX_ALIGNMENT)`의 결과(`unsigned long`)를 `const int target`과 비교한다. 이 코드는 CBRD-28550(PR #8889, 2026-12-09 반영)에서 추가되었다.

**영향**: GCC 11.5에서 develop(`6d83da97f7`)을 빌드하면 Debug(`-O0`)에서 `or_pack_hfid` 경고 6건과 단위 테스트 경고 1건이 나온다. CMake는 `Release`/`RelWithDebInfo` 빌드 타입에 `-Werror`를 붙인다. 따라서 Release 빌드에서는 `network_interface_cl.c`(`-O2`에서는 9건)와 단위 테스트 파일이 모두 컴파일 오류로 멈춘다. 영향 범위는 경고마다 다르다.

- `or_pack_hfid` 경고: GCC 11 이상에서만 난다. CircleCI와 Jenkins 설정이 쓰는 `devtoolset-8`(GCC 8)에서는 나지 않을 것으로 추정한다. CBRD-28068에서도 GCC 8.5는 Release 플래그로 통과하고 GCC 11 이상은 실패한 사례를 확인했다.
- 단위 테스트 경고: C++의 `-Wall`은 GCC 8에서도 `-Wsign-compare`를 켠다. 그래서 GCC 8에서도 `UNIT_TEST_OOS` 또는 `UNIT_TESTS`를 켜고 Release로 빌드하면 실패할 것으로 추정한다. GCC 8 빌드는 실행하지 않았다. 지금은 gha-ci 빌드 단계가 단위 테스트를 컴파일하지 않으므로 공식 CI는 이 경고로 실패하지 않는다. 다만 CBRD-28798(gha-ci 빌드 단계에서 unit_tests 함께 컴파일)이 반영되면 영향을 받을 수 있다.

두 경고 모두 서버나 클라이언트의 실행 동작에는 영향이 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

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

`-O2 -Werror` 결과는 Debug 빌드의 `compile_commands.json`에 있는 해당 파일의 컴파일 명령에서 `-O0`만 `-O2 -DNDEBUG -Werror`로 바꾸어 얻었다. 전체 Release 빌드(`./build.sh -m release build`)는 실행하지 않았다. 그래서 같은 빌드에서 다른 파일이 먼저 실패하는지는 확인하지 않았다.

### ANALYSIS 확인 사항

- `or_pack_hfid` 경고를 없애는 방법은 ANALYSIS에서 정한다. 후보로는 함수 시그니처에서 const를 빼는 방법, 호출부 버퍼를 초기화하는 방법, 경고를 억제하는 방법이 있다. 시그니처를 바꾸면 C 호출부와 C++ 호출부에 미치는 영향도 함께 확인한다.
- 단위 테스트 경고를 고칠 때 비교의 의미(정렬된 길이가 `target`과 같은지)가 바뀌지 않아야 한다.

## Related Issues

- CBRD-28068: GCC 11.5 최적화 빌드에서 파티션 키 반환 코드로 컴파일 실패(해결됨). GCC 11 이상 Release 빌드를 막던 경고 오류를 고친 이슈다.
- CBRD-28550: OOS 단위 테스트 `test_oos_sql_visible_version.cpp`의 경고 코드를 추가한 이슈다.
- CBRD-28798: gha-ci 빌드 단계에서 unit_tests를 함께 컴파일하자는 제안 이슈. 반영되면 단위 테스트 경고가 공식 CI에도 영향을 줄 수 있다.

## Acceptance Criteria

- GCC 11 이상으로 develop을 Debug 빌드할 때 위 두 종류의 경고가 나지 않는다(단위 테스트는 `UNIT_TEST_OOS`를 켠 빌드 기준).
- GCC 11 이상으로 `-O2 -DNDEBUG -Werror`를 적용해 `network_interface_cl.c`와 `test_oos_sql_visible_version.cpp`를 컴파일할 때 오류가 나지 않는다.
- 클라이언트-서버 요청 패킷의 내용과 해당 단위 테스트의 검증 의미는 바뀌지 않는다.
