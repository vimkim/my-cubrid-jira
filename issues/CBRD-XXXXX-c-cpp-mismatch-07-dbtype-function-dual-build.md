# [C/C++][API] dbtype_function.i 를 C 와 C++ 로 이중 빌드하면서 생긴 __cplusplus 분기를 없애고 구현을 하나로 맞춘다

**한 줄 요약**: `db_get_*`/`db_make_*` 구현을 담은 `dbtype_function.i` 가 C(export용)와 C++(static inline)로 두 번 컴파일되는데, 2026-11-26 `6f5ac7a9f9` 가 C++ 에서만 도는 `#if defined (__cplusplus)` 분기를 넣어 `db_get_numeric_precision_and_scale` 과 `db_make_numeric` 의 두 복사본이 달라졌다. 이를 정리해 한 소스가 두 언어에서 다르게 동작하지 않게 하는 Sub-task 다.

## Issue Triage

**이슈 수행 목적**: 공개 API 로 export되는 복사본과 엔진 내부의 inline 복사본이 같은 소스에서 같은 검사와 같은 결과를 내게 한다. `.i` 에 새 로직을 넣을 때 "C 빌드에서는 C++ 함수를 부를 수 없다"는 이유로 언어별 분기를 만들 필요가 없게 한다.

**이슈 수행 이유**: `src/compat/dbtype_function.c` 는 공개 API 를 unmangled 이름으로 export하려고 진짜 C 로 빌드된다. 같은 `dbtype_function.i` 를 C++ TU 들은 `dbtype.h` 를 통해 static inline 으로 포함한다. CBRD-28289 의 수정은 `numeric_get_precision_digits` (C++ 링키지)를 불러야 했고, C 빌드에서는 부를 수 없어서 `.i:1060-1080`, `.i:1686-1694` 를 `__cplusplus` 로 감쌌다. 코드 주석도 "The C build of this file cannot call the counter, which is C++"라고 적고 있다.

**영향**: 코드로 확인한 범위에서 정상 값에 대한 결과는 두 복사본이 같다. 차이는 (1) Debug 빌드의 불변식 검사가 export 복사본에 없고, (2) 헤더의 자릿수가 0인 비정상 고정 NUMERIC 값을 Release 에서 C++ 복사본만 보정한다는 점이다. 엔진 내부의 호출은 모두 C++ 복사본을 쓰고, export 복사본은 외부 C API 클라이언트가 쓴다. 당장 관측되는 결과 차이는 없지만, 같은 소스가 언어에 따라 갈라지는 구조라 이후 수정 때마다 차이가 커질 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 코드로 확인한 후보는 아래 "ANALYSIS 후보"에 적었다.

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task 07이다. 한 소스를 C 와 C++ 로 이중 빌드하는 `dbtype_function.i` 의 동작 차이를 다룬다.

### 이중 빌드 구조

| 빌드 | 진입 | 결과 |
|---|---|---|
| C (`gcc`) | `src/compat/dbtype_function.c` 가 `API_ACTIVE_CHECKS` 를 정의하고(`:21`) `dbtype_function.h`(가드 `_NO_INLINE_DBTYPE_FUNCTION_`, `:23-24`)와 `dbtype_function.i`(`:42`)를 include한다 | `.i` 의 함수가 C 링키지의 외부 함수로 export된다. `cubridsa`, `cubridcs`, `cubridcs_mc` 에 들어간다 |
| C++ (`g++`) | C++ TU 가 `dbtype.h:213` 에서 `dbtype_function.i` 를 include한다 | `.i:26` 의 `#if !defined (_NO_INLINE_DBTYPE_FUNCTION_)` 블록이 `STATIC_INLINE` 프로토타입을 주므로 각 TU 에 static inline 복사본이 생긴다 |

- `dbtype_function.c` 를 C 로 빌드하는 설정은 `sa/CMakeLists.txt:66-68,739-744`, `cs/CMakeLists.txt:66-68,567-572` 의 `COMPAT_SOURCES_C` → `LANGUAGE C` 다.
- 한 프로세스에 두 복사본이 함께 있다. 예를 들어 `trigger_description.cpp.o` 는 `dbtype.h` 없이 `dbtype_function.h` 만 include해서 `db_get_string`, `db_value_is_null`, `db_value_type` 를 out-of-line 으로 참조하고(`nm -u`), 런타임에는 C 로 빌드된 export 복사본이 불린다. 서베이에서는 `authenticate_cache.cpp`, `schema_class_truncator.cpp`, `schema_system_catalog_install.cpp`, `trigger_description.cpp` 4개(각각 `cubridsa`, `cubridcs`)가 이렇게 export 복사본을 쓴다. 어느 구현이 불리는지가 include 순서에 달려 있다.
- `API_ACTIVE_CHECKS` 에 따른 인자 검사는 export 복사본에만 있다. 이것은 의도된 기존 차이다.

### 언어별 분기 (`6f5ac7a9f9`, 2026-11-26, [CBRD-28289](https://jira.cubrid.org/browse/CBRD-28289))

1. `src/compat/dbtype_function.i:1060-1080`, `db_get_numeric_precision_and_scale`: 고정 NUMERIC(`precision != DB_DEFAULT_NUMERIC_PRECISION`)의 NULL 이 아닌 값에 대해 C++ 에서만 다음을 한다.
   - `value_digits == 0` 이면 `assert (false)` 후 `numeric_get_precision_digits` 로 자릿수를 다시 계산하고 최소 1로 보정한다.
   - Debug 에서는 헤더의 자릿수가 계수의 실제 자릿수와 같은지 assert한다.
2. `src/compat/dbtype_function.i:1686-1694`, `db_make_numeric`: `!NDEBUG && __cplusplus` 에서만 넘겨받은 `digits` 가 계수의 실제 자릿수와 같은지 assert한다.

C 빌드가 이 분기를 쓸 수 없는 이유는 `src/query/numeric_opfunc.h:242` 의 `extern int numeric_get_precision_digits (uint8_t * calc_buf);` 가 `extern "C"` 없이 선언되어 `_Z28numeric_get_precision_digitsPh` 로만 export되기 때문이다.

### 실제 동작 차이 판단 (Refactoring 으로 분류한 근거)

- `db_make_numeric` 는 고정 NUMERIC 에 대해 `assert (digits > 0)` 후 `header.precision = digits` 를 저장한다. 정상 경로로 만든 값은 헤더 자릿수가 0이 아니므로 1번의 보정 분기에 들어가지 않는다. 이 분기는 코드 자체가 `assert (false)` 로 표시한 "있어서는 안 되는 상태"에 대한 방어다.
- 2번은 Debug 전용 assert 이므로 Release 동작에는 영향이 없다.
- develop `ee957d8b63` 의 Debug 빌드 트리에서 모든 오브젝트의 `nm -u` 를 확인한 결과, `db_get_numeric_precision_and_scale` 이나 `db_make_numeric` 를 out-of-line 으로 참조하는 엔진 오브젝트는 없었다. 엔진 내부의 호출은 모두 C++ inline 복사본을 쓰고, 두 함수의 export 복사본은 외부 C API 클라이언트만 쓴다.
- 따라서 정상 입력에 대한 결과는 같고, 현재 관측 가능한 결함은 확인하지 못했다. 이 이슈는 동작 결함 수정이 아니라 이중 빌드 구조의 정리(Refactoring)로 분류한다. 외부 클라이언트가 Release 라이브러리에 `digits = 0` 을 넘겨 헤더 자릿수가 0인 값을 만드는 경우에는 두 복사본의 `*digits` 결과가 달라진다(C 0, C++ 1 이상). 이 경로가 실제로 문제가 되는지는 ANALYSIS 에서 확인한다.

### C/C++ 불일치인 이유

엔진의 거의 모든 코드가 C++ 로 컴파일되면서 새 helper(`numeric_get_precision_digits` 등)는 C++ 링키지로 만들어진다. 반면 `dbtype_function.c` 는 공개 API 를 unmangled 로 내보내려고 C 로 남아 있어, `.i` 에 들어가는 코드는 C 에서도 유효하고 C 링키지 함수만 불러야 한다. 이 제약을 지키지 못하면 `__cplusplus` 분기로 두 복사본을 갈라야 하고, 그 결과 한 소스의 두 복사본이 서로 다른 검사와 결과를 갖게 된다.

### ANALYSIS 후보

- **`dbtype_function.c` 를 C++ 로 빌드한다**: `dbtype_function.h:235-392` 가 이미 이 API 에 `extern "C"` 를 주므로 export 이름은 unmangled 로 유지될 것으로 보인다. 그러면 `.i` 의 `__cplusplus` 분기를 지울 수 있다. 진짜 C TU 하나가 줄어든다. export 심볼 목록이 바뀌지 않는지 `nm -D` 로 비교해야 한다.
- **`numeric_get_precision_digits` 에 C 링키지를 준다**: C 빌드도 같은 helper 를 부를 수 있어 분기를 없앨 수 있다. 다만 `.i` 의 C 제약은 그대로 남는다.
- 함께 검토할 사항: include 순서에 따라 export 복사본과 inline 복사본이 섞여 불리는 4개 오브젝트를 한쪽으로 맞출지 정한다.

### 관련 이슈

- [CBRD-28289](https://jira.cubrid.org/browse/CBRD-28289) (Resolved): `__cplusplus` 분기를 넣은 `6f5ac7a9f9` 의 이슈다.
- [CBRD-28979](https://jira.cubrid.org/browse/CBRD-28979) (Open, CBRD-28952 하위): 5번 항목이 같은 이중 빌드 구조에서 나온 결함이다. `db_make_error` 의 `CHECK_1ARG_ERROR` 는 `API_ACTIVE_CHECKS` 가 정의된 export 복사본에서만 동작하고, inline 복사본을 쓰는 `db_method_static.cpp` 에서는 빈 매크로가 된다. 개별 결함은 CBRD-28979 가 다루고, 이 이슈는 두 복사본이 갈라지는 구조를 다룬다.

## Acceptance Criteria

- `src/compat/dbtype_function.i` 에 `__cplusplus` 에 따라 동작이 달라지는 분기가 없다.
- export되는 `db_get_numeric_precision_and_scale`, `db_make_numeric` 이 엔진 내부 복사본과 같은 결과를 내고, 의도된 `API_ACTIVE_CHECKS` 인자 검사 외에는 같은 검사를 한다.
- `libcubridcs`, `libcubridsa` 의 `db_*` export 심볼 목록(unmangled 이름)이 수정 전과 같다.
- CUBRID GitHub Actions CI 가 통과한다.
