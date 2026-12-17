헤더 후속 서베이에서 찾은 헤더 ODR/링키지 항목을 이 이슈의 범위에 추가할 것을 제안합니다.

**결론**

- 이 이슈의 4곳과 같은 성격, 즉 C++ 규칙에 우연히 기대어 지금은 문제가 없는 헤더 정의 8건을 찾았습니다. 모두 Low이고, 실제 프로세스에서 동작이 바뀌는 경우는 없었습니다.
- 별도 Sub-task를 만들 만큼 크지 않아 이 이슈에 "5. 헤더 ODR/링키지" 항목으로 붙이는 것을 제안합니다. 범위를 넓히지 않기로 하면 나중에 새 Low Sub-task로 분리하겠습니다.
- `need_clear_type` 은 공개 헤더 관점에서 이미 [CBRD-29100](https://jira.cubrid.org/browse/CBRD-29100) 2번이 다룹니다. 여기서는 라이브러리 안에서 C TU와 C++ TU가 `DB_VALUE` 를 다르게 보는 부분만 다룹니다.

**근거: 측정 방법과 결과 (develop `ee957d8b63`, GCC 11.5, `build_preset_debug_gcc`)**

- 1543개 TU를 compile_commands의 옵션에서 최적화/디버그 옵션만 `-O0 -g0 -flto -fno-fat-lto-objects` 로 바꿔 다시 컴파일했습니다(진짜 C TU 포함). 그 뒤 `g++ -flto -Wodr -Wlto-type-mismatch` 로 라이브러리마다, 그리고 한 프로세스에 함께 올라가는 오브젝트 묶음 42개마다 링크해 경고를 모았습니다. LTO 오브젝트는 저장소 밖에서 만들고 지웠습니다.
- 라이브러리 단독: `cubrid` 0건, `cascci` 0건, `cubridsa`/`cubridcs`/`cubridcs_mc` 각 3건입니다.
- 프로세스 42개 기준: 서로 다른 경고 6건이고, 근본 원인은 5개입니다(아래 1~5).
- `-Wodr` 는 inline 함수 본문을 비교하지 않습니다. 그래서 debug 빌드 오브젝트의 weak COMDAT 본문을 따로 비교했습니다. 본문이 다른 경우는 모두 PIC/PIE 코드 생성 차이나 예외 정리 코드 유무였고, 의미가 다른 inline 본문은 0건이었습니다.

| # | 항목 | 위치 | 현재 영향 |
|---|---|---|---|
| 1 | `DB_VALUE::need_clear` 가 C에서는 `char`, C++에서는 `bool` | `src/compat/dbtype_def.h:37-42`, `:1176` | 레이아웃 같음. C 코드는 0/1만 씀 |
| 2 | `struct find_id_info` 가 두 가지로 정의됨 | `src/parser/cnf.c:46`, `src/parser/view_transform.c:81` | 이 타입으로 export되는 심볼 없음 |
| 3 | `unittests_lf` 가 `UNITTEST_LF` 로 `lf_tran_entry` 에 필드 2개 추가 | `src/base/lock_free.h:147-151`, `util/CMakeLists.txt` 의 `unittests_lf` | 테스트 바이너리 한정 |
| 4 | `T_CCI_CUBRID_STMT` 가 엔진에서는 `int`, `libcascci` 에서는 enum | cubrid-cci `979c91f3` `src/cci/cas_cci.h:523-524`, 엔진 `dblink_scan.c:42`, `dblink_2pc.c:29`, `name_resolution.c:58` | x86-64에서 크기와 표현 같음 |
| 5 | `T_CCI_U_TYPE` enumerator 이름 차이 | `src/broker/broker_cas_cci.h:133-134` vs cubrid-cci `cas_cci.h:344-345` | 값 같음 |
| 6 | `csql_lexer.c` 를 C++로 바꾸면 `yy_buffer_state` 가 두 가지가 됨 | 생성 `csql_lexer.c`(C flex) vs `load_lexer.cpp`(`%option c++`, `src/loaddb/load_lexer.l:84`) | 지금은 C라 만나지 않음 |
| 7 | 헤더의 `const std::string` 이 TU 3개에서 따로 생성/소멸 | `src/object/identifier_store.hpp:36` | 2개는 쓰이지 않음 |
| 8 | 헤더 const 약 124개가 TU마다 복사되고, `.h` 의 non-static const는 C++ 규칙에서만 성립 | `log_lsa.hpp:117-124`, `log_2pc.h:41-43`, `log_impl.h:195-196`, `page_buffer.h:267`, `scan_manager.h:943-946` | debug에서 라이브러리당 `.rodata` 약 54KB, `-O2` 에서는 거의 사라짐 |

**근거: 항목별 내용**

1. 진짜 C로 빌드되는 `dbtype_function.c`, 생성 `csql_grammar.c`, `csql_lexer.c` 와 나머지 C++ TU가 `DB_VALUE` 를 다른 타입으로 봅니다. LTO는 `this_parser`, `parent_parser` 의 타입 불일치로 보고합니다(`cubridsa`/`cubridcs`/`cubridcs_mc` 프로세스 35개). C 코드가 0/1이 아닌 값을 쓰기 시작하면 C++ 쪽에서 잘못된 `bool` 이 됩니다. 후보는 두 언어 모두 `bool` 로 맞추는 것입니다.
2. C에서는 구조체 태그에 링키지가 없어 문제가 없었습니다. C++에서는 namespace 스코프 클래스 이름이 프로그램 전체에서 하나여야 합니다. 후보는 이름을 바꾸거나 익명 namespace에 넣는 것입니다.
3. `unittests_lf` 는 `lock_free.c` 를 `UNITTEST_LF` 로 직접 컴파일하고 `libcubrid` 도 링크합니다. 두 쪽이 같은 `LF_TRAN_SYSTEM` 전역 12개를 export하는데 엔트리 레이아웃이 다릅니다. 테스트가 `libcubrid` 의 트랜잭션 시스템을 쓰지 않는 것으로 보여 실행 영향은 추정만 했습니다.
4. 함수 선언은 `extern "C"` 지만 매개변수 타입이 `int` 와 enum으로 달라 C++ 타입 규칙에서만 ODR 위반이 됩니다. `cci_get_result_info` 에서 `cci_applier` 를 뺀 프로세스 41개에 나옵니다. 이 이슈 3번의 `cci_xa.h`, `xid_t` 이중 정의와 같은 CCI 헤더 경계 문제입니다.
5. 값은 같고 이름만 다릅니다. `broker_cas_cci.h` 의 CAUTION 주석이 이미 두 복사본을 맞춰야 한다고 적고 있습니다.
6. 6번은 이 이슈의 "깨지는 조건"과 같은 종류입니다. C 스캐너를 C++로 옮기는 작업에서 먼저 처리해야 합니다.
7. C++에서 namespace 스코프 `const` 는 internal linkage라, 링크 오류 없이 TU마다 객체가 생깁니다. 다른 TU의 정적 초기화 중에 이 값을 읽으면 초기화 순서 문제가 될 수 있습니다(현재 그런 호출은 없음). 후보는 `inline constexpr std::string_view` 입니다.
8. 같은 이유로 헤더 const가 TU마다 복사됩니다. `log_2pc.h`, `log_impl.h`, `page_buffer.h`, `scan_manager.h` 의 non-static 정의는 C TU 두 개가 include하면 중복 정의 링크 오류가 납니다. 지금은 진짜 C TU 6개의 include 범위에 이 헤더들이 없습니다. inline 함수가 이 상수를 참조로 쓰는 곳(예: `log_lsa.hpp:200`)은 형식상 ODR 위반이지만 값이 같아 관찰되는 차이는 없습니다. 후보는 `inline constexpr` 로 바꾸는 것입니다.

**참고**

- `libcubridsa` 와 `libcubridcs` 를 한 프로세스에 올리면 타입 21개, 함수/변수 37개가 충돌합니다. 지금 두 라이브러리를 함께 올리는 경로는 없습니다. "한 프로세스에 엔진 라이브러리 하나" 제약을 이 이슈의 문서화 대상에 넣을지 함께 검토해 주세요.
- 측정은 Linux debug-gcc preset만 대상으로 했습니다. Windows와 Release 빌드는 보지 않았습니다.
