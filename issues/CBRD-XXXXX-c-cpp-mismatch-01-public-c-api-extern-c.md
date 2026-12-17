# [C/C++][API] 공개 헤더 db_date.h, db_elo.h 에 extern "C" 가 없어 C 클라이언트가 libcubridcs 에 링크되지 않는다

**한 줄 요약**: 설치되는 공개 C API 헤더 `db_date.h`, `db_elo.h` 에 `extern "C"` 가 없어 함수 64개가 C++ mangled 이름으로만 export되고, Linux 에서 이 함수를 부르는 C 프로그램은 `undefined reference` 로 링크에 실패한다. 2018년 `29ee98f611` 이후의 회귀이며, 같은 부류인 `cci_xa.h` 와 C 클라이언트용 `bool` 정의를 함께 다룬다.

## Issue Triage

**이슈 수행 목적**: 설치되는 공개 C API 헤더에 선언된 함수가 모두 C 링키지(unmangled 이름)로 export되어, C 프로그램이 `dbi.h` 와 `libcubridcs` 만으로 링크되게 한다. 같은 실수가 다시 들어오지 않도록 C 클라이언트 링크를 확인하는 테스트를 둔다.

**이슈 수행 이유**: `libcubridcs` 는 C++ 로 빌드되므로 `extern "C"` 가 없는 헤더의 함수는 mangled 이름(`_Z17db_date_to_stringPciPj`)으로 export된다. `dbi_compat.h`(설치 시 `dbi.h`)는 `db_date.h`, `db_elo.h` 를 자신의 `extern "C"` 블록이 열리기 전에 include하고, 두 헤더 자체에는 `extern "C"` 가 없다. develop `ee957d8b63` 에서 C 클라이언트 링크 실패를 재현했다.

**영향**: CUBRID C API 로 날짜/시간 변환(`db_date_to_string`, `db_string_to_datetime` 등 55개)이나 LOB(`db_elo_size` 등 9개) 함수를 쓰는 C 프로그램은 Linux 에서 빌드되지 않는다. 같은 코드를 C++ 로 컴파일하면 링크되므로, C 로만 빌드하는 사용자에게만 드러난다. 이름이 바뀌는 수정이므로 현재 mangled 이름에 링크된 기존 C++ 바이너리와의 호환성을 ANALYSIS 에서 판단해야 한다. Windows 는 `.def` 파일이 undecorated 이름을 export해 영향이 없을 것으로 추정하지만 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 코드로 확인한 후보는 두 헤더를 `#ifdef __cplusplus extern "C" { #endif` 로 감싸고, 설치 헤더로 C 프로그램을 컴파일해 `libcubridcs` 에 링크하는 ctest 를 추가하는 것이다.

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task 01이다. 설치되는 공개 C API 헤더의 링키지를 다룬다.

### 현재 동작

- `cubrid/CMakeLists.txt` 는 `dbi_compat.h` 를 `dbi.h` 로 이름을 바꿔 설치하고, `db_date.h`, `db_elo.h`, `dbtype_function.h` 등을 `${CUBRID_INCLUDEDIR}` 에 함께 설치한다.
- `src/compat/dbi_compat.h:46-47` 은 `db_date.h`, `db_elo.h` 를 include한 뒤 `:50-52` 에서 자신의 `extern "C"` 블록을 연다. 두 헤더는 이 블록 밖에 있다.
- `src/compat/db_date.h` (extern 선언 56개, 예: `:35 extern int db_date_to_string (char *buf, int bufsize, DB_DATE * date);`)와 `src/compat/db_elo.h` (9개, 예: `:41 extern DB_BIGINT db_elo_size (DB_ELO * elo);`)에는 `__cplusplus` 나 `extern "C"` 가 전혀 없다.
- 반면 `dbtype_function.h:235` 에는 `extern "C"` 가 있어 `db_make_int`, `db_get_int` 는 unmangled 이름으로 export된다.
- 서베이에서 설치 헤더에 선언된 함수 759개를 `gcc -aux-info` 로 추출해 `libcubridcs`, `libcubridsa`, `libcascci`, `libcmstat` 의 unmangled export와 대조했다.
  - mangled 이름으로만 export되는 함수: 64개 (`db_date.h` 55개, `db_elo.h` 9개)
  - 선언만 있고 export되지 않는 함수: 5개 (`db_auth_login`, `db_auth_logout`, `db_set_argument_domain`, `db_col_coerce`, `is_leap_year`)

### C/C++ 불일치인 이유

라이브러리는 C++ 로 빌드되지만 C API 를 제공한다. C++ 컴파일러는 `extern "C"` 가 없는 선언에 C++ 링키지를 주므로, 헤더 하나에서 `extern "C"` 가 빠지면 그 헤더의 함수 이름이 조용히 C++ mangling 으로 바뀐다. CUBRID 내부 코드는 모두 C++ 로 컴파일되어 같은 mangled 이름을 참조하므로 빌드와 CI 에서는 드러나지 않는다. C 클라이언트를 빌드하는 CI 단계도 없다.

### 이력

- `29ee98f611` (2018-10-23, [CBRD-21949](https://jira.cubrid.org/browse/CBRD-21949) "Remove dbi_compat duplicates")가 `dbi_compat.h` 의 `extern "C"` 영역 안에 있던 선언(`extern int db_date_to_string (...)`, `extern int64_t db_elo_size (...)` 등)을 지우고 그 자리를 `#include "db_date.h"`, `#include "db_elo.h"` 로 바꿨다. 이때 두 헤더에 `extern "C"` 를 추가하지 않았다.
- 이 커밋은 `v10.2` 태그에 포함되고, `v10.2`, `v11.0`, `v11.2`, `v11.3`, `v11.4` 태그의 `src/compat/db_date.h` 에도 `extern "C"` 가 없다(소스로만 확인, 릴리스 빌드로 재현하지 않음).

### 함께 다룰 범위

1. **`cci_xa.h` 의 `extern "C"` 누락 (cubrid-cci 저장소)**: `cubrid-cci/src/cci/cci_xa.h:75-77` 은 `cci_xa_prepare`, `cci_xa_recover`, `cci_xa_end_tran` 을 `extern "C"` 없이 선언한다. `cas_cci.h` 의 나머지 CCI API 는 `extern "C"` 안에 있다. 그 결과 `libcascci.so` 는 `cci_xa_prepare(int, xid_t*, T_CCI_ERROR*)` 등 3개를 mangled 이름으로 export하고, 서버(`src/query/dblink_2pc.c:33,135,379`)도 mangled 이름으로 참조한다. `cci_xa.h` 는 설치 헤더 목록(`cubrid-cci/cci/CMakeLists.txt:219`)에 없어 외부 사용자 영향은 작지만, CCI 의 다른 API 와 링키지가 다르다. 서버 쪽 의존 구조는 Sub-task 08에서 다룬다.
2. **C 클라이언트에 주는 `bool` 정의**: `src/compat/dbi_compat.h:30-32` 는 C 에서 `#define bool char` 를 정의한다. `dbtype_def.h:38-42` 도 `need_clear_type` 을 C++ 에서는 `bool`, C 에서는 `char` 로 정의한다. 서베이의 레이아웃 비교(공개 타입 31개)에서 C 와 C++ 의 크기와 정렬은 같았다. 그러나 다음 차이가 있다.
   - 라이브러리 함수 20여 개가 C++ 쪽에서는 `bool` 을 받거나 돌려주는데 C 쪽 선언은 `char` 다(예: `db_value_is_null`, `db_make_numeric` 의 `is_value_negative`). x86-64 SysV ABI 에서 `bool` 은 0 또는 1이어야 하므로, C 클라이언트가 2 같은 값을 넘기면 라이브러리가 예상하지 않은 값을 받는다(실제 오동작은 확인하지 않음).
   - C 클라이언트가 `<stdbool.h>` 를 먼저 include하면 `dbi.h:31` 에서 `warning: "bool" redefined` 가 나고, 그 TU 의 나머지 코드에서 `bool` 이 `char` 로 바뀐다(GCC 11.5 `-std=gnu99` 로 확인).

## Test Build

- develop `ee957d8b63`, Linux x86-64, GCC 11.5.0 (Red Hat 11.5.0-5), `build_preset_debug_gcc` (Debug)
- 헤더: 설치 대상 헤더(`dbi_compat.h` 를 `dbi.h` 로 바꾼 것, `dbtran_def.h`, `dbtype_def.h`, `db_set_function.h`, `dbtype_function.h`, `db_date.h`, `db_elo.h`, `cache_time.h`, `error_code.h`)를 한 디렉터리에 복사해 사용했다. 설치 디렉터리의 `include` 와 같은 구성이다.
- 라이브러리: 빌드 트리의 `cs/libcubridcs.so`

## Repro

1. export 이름 확인

```bash
nm -D build_preset_debug_gcc/cs/libcubridcs.so.11.5 | grep -E 'db_date_to_string|db_elo_size|db_make_int$'
```

```
00000000005e8f3b T db_make_int
00000000005647eb T _Z11db_elo_sizeP6db_elo
0000000000561c9f T _Z17db_date_to_stringPciPj
```

2. 최소 C 클라이언트 `linktest.c`

```c
#include "dbi.h"
#include "db_date.h"
#include "db_elo.h"
int main (void)
{
  char buf[64];
  DB_DATE d = 0;
  DB_VALUE v;
  db_make_int (&v, 1);            /* extern "C" (dbtype_function.h) */
  db_date_to_string (buf, sizeof buf, &d);   /* db_date.h, no extern "C" */
  db_elo_size ((DB_ELO *) 0);                 /* db_elo.h, no extern "C" */
  return db_get_int (&v);
}
```

3. 같은 파일을 C 와 C++ 로 각각 링크 (`$INC` 는 위 헤더 디렉터리, 설치본에서는 `$CUBRID/include`)

```bash
gcc -x c -I"$INC" linktest.c -Lbuild_preset_debug_gcc/cs -lcubridcs -o /dev/null
g++ -x c++ -I"$INC" linktest.c -Lbuild_preset_debug_gcc/cs -lcubridcs -o /dev/null
```

## Expected Result

C 로 컴파일한 프로그램이 C++ 로 컴파일한 것과 똑같이 링크된다. 공개 헤더에 선언된 함수는 모두 unmangled 이름으로 export된다.

## Actual Result

C 로 컴파일하면 링크가 실패한다 (exit 1). `db_make_int`, `db_get_int` 는 해석되고 `db_date.h`, `db_elo.h` 의 함수만 실패한다. C++ 로 컴파일하면 링크된다 (exit 0).

```
ld: <임시 오브젝트>.o: in function `main':
linktest.c:(.text+0x37): undefined reference to `db_date_to_string'
ld: linktest.c:(.text+0x41): undefined reference to `db_elo_size'
collect2: error: ld returned 1 exit status
```

(`ld` 경로와 임시 오브젝트 경로는 줄였다.)

## ANALYSIS 질문

- **기존 C++ 바이너리 호환성**: `extern "C"` 를 추가하면 export 이름이 `_Z17db_date_to_stringPciPj` 에서 `db_date_to_string` 으로 바뀐다. `v10.2` 이후 이 헤더로 빌드된 C++ 응용은 mangled 이름을 참조하므로, 다시 빌드하지 않으면 새 `libcubridcs` 를 로드할 때 `undefined symbol` 로 실패한다. 다음 중 무엇을 택할지 정해야 한다.
  - 이름만 바꾸고 릴리스 노트에 C++ 응용의 재빌드를 안내한다.
  - 전환 기간 동안 기존 mangled 이름도 함께 export한다(예: C++ 링키지의 얇은 전달 함수를 별도 `.cpp` 에 둔다).
- **Windows**: `win/cubridcs/cubridcs.def` 는 `db_date_to_string`(`:105`), `db_elo_size`(`:931`)를 undecorated 이름으로 나열한다. Windows 에서 C 클라이언트가 실제로 링크되는지, 헤더 변경이 `.def` 와 충돌하지 않는지 확인이 필요하다.
- **나머지 설치 헤더**: 64개 외에 설치 헤더 전체를 같은 방식으로 점검할지, export되지 않는 선언 5개를 지울지 정한다.
- **`cci_xa.h`**: cubrid-cci 저장소 PR 로 `extern "C"` 를 추가할지, 엔진 쪽에서 감쌀지 정한다. 이름이 바뀌므로 `libcascci` 와 서버를 함께 배포해야 한다.
- **`bool`**: C 모드에서 `#define bool char` 대신 `<stdbool.h>` 를 쓰면 C 클라이언트의 함수 인자 타입이 `_Bool` 로 바뀐다. 기존 C 클라이언트의 소스 호환성 영향을 판단한다.

## Acceptance Criteria

- 설치 헤더만으로 C(C99 이상) 프로그램을 컴파일해 `libcubridcs` 에 링크하는 테스트가 ctest 또는 CI 에 있고 통과한다. 이 테스트는 `db_date.h`, `db_elo.h` 함수를 하나 이상 호출한다.
- `nm -D libcubridcs.so` 에서 `db_date.h`, `db_elo.h` 에 선언된 함수가 unmangled 이름으로 보인다.
- 기존 C++ 바이너리 호환성에 대한 결정이 이슈에 기록되고, 필요하면 릴리스 노트에 반영된다.
