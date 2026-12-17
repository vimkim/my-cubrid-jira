# [C/C++][CI] C++ 코드가 든 .c 파일의 포매터와 확장자 정책 결정 (GNU indent 유지 여부, .c→.cpp rename, 신규 .c 금지)

**한 줄 요약**: 엔진 `.c` 파일 대부분은 C++17로 컴파일되고 213개는 이미 C++ 전용 기능을 쓴다. 그런데 CI 포매터는 확장자를 보고 C 전용 GNU `indent`를 적용해 방어되지 않은 C++ 코드를 망가뜨리고, 도구와 사람은 `.c`를 C로 받아들인다. 포매터를 바꿀지, 파일을 `.cpp`로 rename할지, 신규 `.c`만 막을지 ANALYSIS에서 결정하는 Task다.

## Issue Triage

**이슈 수행 목적**: C++로 컴파일되는 `.c` 파일을 어떤 포매터로 다루고 어떤 확장자로 둘지 팀 정책을 정한다. 그래서 C++ 코드가 C 포매터에 망가지지 않고, 파일 이름이 실제 컴파일 언어를 드러내게 한다.

**이슈 수행 이유**: `.github/workflows/codestyle.sh:23-26`은 `.c`/`.h`/`.i`에 `indent -l120 -lc120`을 적용하고, CI `code-style` 잡(`.github/workflows/check.yml:85-131`)은 그 결과에 diff가 남으면 실패한다. GNU `indent`는 C++를 이해하지 못한다(2017년 `6cf2f857ee`). 그래서 `.c` 파일 94개에 `INDENT-OFF/ON` 블록 617개를 손으로 넣어 방어하고 있고, 방어되지 않은 C++ 코드는 `std::lock_guard < std::mutex >`, `DB_VALUE & result`, 0열로 밀린 range-for처럼 망가진 채 트리에 들어와 있다. 2017년 C++ 컴파일 전환 뒤 `.c→.cpp` rename은 10건뿐이고, 2025-01-01 이후에도 `.c` 파일 32개가 새로 추가되었다.

**영향**: 동작 영향은 없다. 망가진 코드도 컴파일은 된다. 대신 리뷰어가 `DB_VALUE & result`를 비트 AND로, `x:v`를 range-for가 아닌 다른 문법으로 잘못 읽을 수 있다. 기여자는 C++ 구문마다 `INDENT-OFF`를 손으로 넣어야 하고, `.c`에서는 프로젝트의 C++ 스타일(astyle)을 쓸 수 없다. git hunk 헤더, GitHub 언어 통계, 확장자로 언어를 정하는 정적 분석 도구도 이 파일들을 C로 다룬다. 신규 `.c` 파일이 계속 생기므로 결정이 늦을수록 정리 대상이 늘어난다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 아래 후보 중 정책을 결정한다. 이 Task의 완료 결과는 결정과 그 근거, 후속 구현 Sub-task 분할안이다.

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task로, `.c` 파일이 C++로 컴파일된다는 사실과 포매터, 확장자, 개발 관행이 어긋나는 문제를 하나의 정책 결정으로 묶는다. 기준은 `develop` `ee957d8b63`이다.

### 1. 포매터: C 전용 GNU `indent`가 C++ 코드를 망가뜨린다 (D-2, High)

- 포매터 선택은 확장자로 한다. `codestyle.sh:23-29`에서 `.c|.h|.i`는 GNU `indent`, `.cpp|.hpp|.ipp`는 `astyle --style=gnu ...`이다. CI는 `check.yml:100-105`에서 `indent` 2.2.11을 빌드하고 `:118-124`에서 변경 파일 전체를 다시 포맷해 diff가 있으면 실패한다. 같은 스크립트가 `lefthook.yml`의 pre-commit 훅에서도 돈다.
- 원래 결정(`6cf2f857ee`, 2017-08-03, CBRD-21524): "I considered to replace indent with astyle, but I'm unhappy with its output of C code. ... Since indent does not understand C++, I did manual formatting and disable indent for C++ block." 이 우회는 `src/AGENTS.md`의 "Protecting C++ syntax in `.c`/`.h` files" 절에도 적혀 있다.
- 방어 규모: `.c` 파일 94개에 `INDENT-OFF/ON` 블록 617개(OFF 표시 618개)가 있다. 정규식 분류로 약 509개 블록이 C++ 토큰(`::`, `std::`, 템플릿, 참조, 람다)을 담는다. `.h` 41개 파일에도 OFF 표시 90개가 있다. 모듈별로 storage 178, query 160, transaction 135개이고, 파일별로는 `heap_file.c` 120개가 가장 많다.
- 이미 망가진 채 CI를 통과한 코드(`.c` 파일, 표본):
  - 템플릿 35곳: `src/base/message_catalog.c:529` `std::lock_guard < std::mutex > lock (g_msgcat_mutex);`, `src/broker/cas_execute.c:4582` `std::vector < T_CALL_PARAM_SLOT > &slots`
  - 참조: `src/communication/network_interface_cl.c:12266` `std::vector < DB_VALUE > &out_args, DB_VALUE & result)`
  - C++ 캐스트 19곳: `static_cast < DWORD > (bufsize)` 형태
  - 람다 5곳: `src/base/system_parameter.c:6666` `static bool is_initialized =[](){`
  - range-for 2곳: `src/query/query_executor.c:20789-20790`에서 `// *INDENT-OFF*`와 `for (const auto & it:internal_class->m_unique_stats.get_map ())`가 모두 0열에 있다. 망가진 뒤에 guard를 씌워 그 상태가 굳었다.
- 재현: `src/loaddb/load_db.c`에서 `INDENT-OFF/ON` 표시만 지우고 `indent -l120 -lc120`을 돌리면 33줄이 바뀐다(`cubload::load_args & args`, 0열로 밀린 range-for, `=[&](const batch & batch)->int {`). 결과는 여전히 컴파일된다. 손상은 가독성과 리뷰에 대한 것이다.

### 2. 저장소 메타데이터와 도구 (D-6, Low)

- 루트 `.gitattributes`가 없다(`msg/`, `pl_engine/`에만 있다). 그래서 `diff=cpp`가 적용되지 않고, 기본 hunk 헤더 규칙(0열에서 시작하는 줄)이 indent가 0열로 민 줄을 고른다. 예: `query_executor.c`의 한 줄을 고치면 hunk 헤더가 `@@ -20793,7 +20793,7 @@ for (const auto & it:internal_class->m_unique_stats.get_map ())`이 된다.
- GitHub 언어 통계는 `linguist-language` 지정이 없어 저장소를 C 40.4MB, C++ 11.3MB로 보여 준다.
- 확장자로 언어를 정하는 정적 분석 도구(cppcheck, compile DB 없는 clang-tidy/clangd, CodeQL build-mode none)도 같은 영향을 받는다. CI cppcheck 문제는 [CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952) 하위의 별도 Sub-task에서 다룬다.

### 3. `__cplusplus` 조건과 C 의미를 전제한 관행 (D-7, D-8, Low)

- `.c` 파일 안의 `__cplusplus` 조건은 3곳이다. `src/query/numeric_opfunc.c:45` `#if defined (__cplusplus)`는 항상 참이라 반대쪽이 죽은 분기다(제거는 상위 Epic의 소규모 결함 Sub-task에서 다룬다). `src/heaplayers/malloc_2_8_3.c:677, 1170`은 서드파티이고 `#include`로만 쓰인다.
- 헤더에는 `__cplusplus` 줄이 181개 파일에 400줄 있다. 진짜 C TU 6개가 남아 있으므로 이 guard는 여전히 필요하다.
- 관행: 루트 `AGENTS.md`는 엔진을 "C/C++17"로만 설명한다. `.c`에 C++를 쓸지 `.cpp`를 새로 만들지에 대한 규칙은 `src/AGENTS.md`의 "Prefer `.cpp` files for new STL-heavy code" 한 줄뿐이다. 파일 머리말에는 C++로 컴파일된다는 표시가 없다. C 전제가 실제로 빌드를 깬 사례도 있다. `4925534e6f`(CBRD-27045)는 `.c` 파일의 VLA 초기화가 Clang C++ 모드에서 실패한 문제를 고쳤고, 그 뒤 `CMakeLists.txt:649-651`에 "CUBRID compiles its .c sources as C++ on purpose"라는 주석과 함께 `-Wno-vla-cxx-extension`이 추가되었다.
- 루트의 `c_to_cpp.sh`는 인자로 받은 디렉터리(인자가 없으면 현재 디렉터리) 아래 모든 `.c`를 `git mv`한다. `src/AGENTS.md`가 "pass a single file"이라고 경고한다.

### 4. 규모: `.c` 확장자는 "C 코드"라는 뜻이 아니다 (A-8)

- 추적되는 `src/**/*.c` 338개 중 324개(Linux 기준)가 `g++ -std=c++17`로 빌드된다. 213개는 이미 C++ 전용 기능을 쓴다.

  | 기능 | 사용하는 `.c` 파일 수 |
  |---|---:|
  | `.hpp` include | 210 |
  | `std::` | 71 |
  | `new` / `delete` | 25 |
  | `template<` | 15 |
  | `namespace` | 10 |
  | C++ 캐스트 | 10 |

- 일부는 C++ 의미에 조용히 의존한다. 예를 들어 `parse_tree.h`의 `struct pt_coll_infer`에는 C++ 전용 생성자가 있고, `type_checking.c`, `semantic_check.c`, `query_rewrite_term.c`의 지역 변수 `PT_COLL_INFER x;`는 이 생성자가 초기화한다고 가정한다. 이 파일들을 C로 컴파일하면 조용히 미초기화가 된다.

### 5. C로 남아야 하는 진짜 C TU 6개와 이유 (A-12)

어떤 정책을 택하든 아래 6개는 C로 남기거나 대체 수단을 마련해야 한다.

| 파일 | C인 이유 | 근거 |
|---|---|---|
| `src/compat/dbtype_function.c` | 공개 C API(`db_get_*`/`db_make_*`)를 mangling 없이 out-of-line으로 export한다. C++ TU는 inline 복사본을 쓴다 | `sa/CMakeLists.txt:739-744` (`COMPAT_SOURCES_C`, `LANGUAGE C`), `cs/CMakeLists.txt:571` |
| `csql_grammar.c` (생성) | bison C 출력. 미해결 심볼은 헤더의 `extern "C"`로 엔진 export에 연결된다 | `sa/CMakeLists.txt:739-744` |
| `csql_lexer.c` (생성) | flex C 출력. 위와 같다 | 같은 위치 |
| `src/cm_common/cm_broker_jni.c` | JNI가 mangling 없는 `Java_*` 이름을 요구한다 | `cm_common/CMakeLists.txt:33-36` |
| `timezones/tzlib/timezones.c` (생성) | C++로는 형 변환 오류로 컴파일되지 않는다. `-fpermissive`로 강제해도 파일 스코프 `const`가 C++에서 internal linkage가 되어 dlsym 대상 심볼 16개 중 1개만 export된다. 사용자 재생성 스크립트도 `gcc`를 부른다 | `src/base/tz_compile.c:4240-4258`, `tz_support.c:315`, `timezones/tzlib/build_tz.sh` |
| `src/executables/gencat.c` | 프로젝트 심볼을 쓰지 않는 독립 도구라 C++로 옮길 이유가 없다(기본값으로 C) | `util/CMakeLists.txt:227` |

### 6. 이력

- `4feb3eb3a6`(2017-08-01, CBRD-21142)이 파일 317개를 한꺼번에 C++ 컴파일로 바꾸고 `c_to_cpp.sh`를 추가했다. 일괄 rename은 실행되지 않았다.
- 그 뒤 `.c→.cpp` rename은 10건뿐이다(예: `31bb216ae7` `double_write_buffer`, `4d078e6e47` `network_interface_sr`·`connection_support`, `8a3ff8901b` connection 모듈 4개). 모두 리팩터링 도중 기회가 될 때 했다.
- 2025-01-01 이후 새로 추가되어 지금도 남아 있는 `.c` 파일은 32개다(예: `optimizer/rewriter/query_rewrite_*.c`, `query/expr_compile.c`, `query/parallel/px_sort.c`, `storage/btree_sort.c`). 같은 기간 `.cpp`/`.hpp`는 237개가 추가되었다.
- PR 검사는 이제 rename된 파일도 새 경로로 검사한다(`.github/actions/changed-files/action.yml:22-24`, [CBRD-28409](https://jira.cubrid.org/browse/CBRD-28409) Resolved). 그래서 `.c→.cpp` rename은 그 PR에서 파일 전체가 astyle 검사를 받는다.

## Options for Analysis

아래는 합의된 설계가 아니라 ANALYSIS에서 비교할 후보다. 세 후보는 섞어 쓸 수 있다(예: (c)를 먼저 적용하고 (a)나 (b)를 단계적으로 진행).

| 후보 방안 | 기대 효과와 장점 | 한계·단점과 실패 조건 | 비용·위험·호환성 | 근거와 ANALYSIS 확인 사항 |
|---|---|---|---|---|
| (a) `.c` 유지, `.c`/`.h`/`.i` 포매터를 astyle 또는 clang-format으로 교체 (또는 CMake 언어 기준으로 선택) | 포매터 손상(D-2)을 직접 없앤다. `INDENT-OFF` 617블록을 걷어 낼 수 있다. 파일 이력과 경로가 그대로라 `git log`, cherry-pick 경로가 바뀌지 않는다 | 확장자 문제(D-6 hunk 헤더와 언어 통계, 확장자 기반 도구의 C 해석)는 남는다. `.gitattributes`와 도구별 설정을 따로 넣어야 한다. 2017년에는 astyle의 C 출력이 마음에 들지 않아 기각되었다 | `.c`/`.h` 전체를 한 번 재포맷하므로 큰 diff가 생긴다. `git blame` 노이즈는 `.git-blame-ignore-revs`로 줄일 수 있다. 재포맷 이전 코드를 release 브랜치로 cherry-pick하면 충돌이 늘어난다. 진짜 C 헤더와 C++ 헤더를 같은 포매터로 다뤄야 한다 | 대표 `.c` 파일(예: `heap_file.c`, 순수 C에 가까운 파일)에 astyle/clang-format을 적용해 출력이 팀 기준에 맞는지 확인한다. 재포맷을 한 번에 할지, 파일을 처음 고칠 때 할지 정한다 |
| (b) C++ 기능을 쓰는 `.c`를 모듈 단위로 `.cpp`로 rename | 포매터(astyle), 정적 분석 도구, hunk 헤더, 언어 통계가 확장자만으로 맞춰진다. 별도 설정이 필요 없다. 2017년에 계획한 방향(`c_to_cpp.sh`)과 같다 | rename된 파일은 그 PR에서 전체가 astyle로 재포맷되므로 rename과 큰 diff가 겹친다. 진짜 C 6개와 C TU가 쓰는 헤더는 그대로 남는다. 모듈 단위로 진행하면 정리가 끝날 때까지 두 방식이 섞여 있다 | `git log --follow`와 `git blame`은 내용 유사도가 높을 때만 rename을 따라간다. rename과 재포맷을 별도 커밋으로 나누어야 한다. rename 이전 코드를 release 브랜치로 cherry-pick할 때 경로가 달라 수작업이 늘 수 있다. CMake 소스 목록(`sa/`, `cs/`, `cubrid/`, `util/` 등)을 함께 고쳐야 한다 | 대상: C++ 기능을 쓰는 `.c` 213개(또는 C++ 토큰이 있는 94개, `INDENT-OFF`가 많은 파일부터). release 브랜치 백포트 빈도와 모듈별 진행 중 작업을 확인한다. rename 전용 커밋으로 `git log --follow`가 유지되는지 표본으로 확인한다 |
| (c) 정책만: 신규 `.c` 금지, 기존 파일은 손댈 때 rename | 당장 비용이 없다. 2025년 이후 32개처럼 새 `.c`가 늘어나는 것을 멈춘다. CI에 "`src/`에 새 `.c` 추가 금지(예외 목록 제외)" 검사를 넣으면 강제할 수 있다 | 기존 324개는 계속 `indent` 아래에 있어 D-2 손상과 `INDENT-OFF` 부담이 그대로다. "손댈 때 rename"은 작은 수정 PR에도 rename과 전체 재포맷을 끌어들여 리뷰를 어렵게 한다 | 비용은 가장 작다. "손댈 때 rename" 규칙을 강제하면 백포트 충돌이 산발적으로 생긴다. 강제하지 않으면 현재 상태와 거의 같다 | 신규 `.c` 금지만 할지 "손댈 때 rename"까지 할지 정한다. 예외(진짜 C 파일, 생성 파일) 목록과 검사 위치(`check.yml`)를 정한다 |

- 현재 상태(기준선): `indent`와 수작업 `INDENT-OFF`로 버티고 있다. 손상은 계속 쌓이고(`query_executor.c:20789`처럼 guard 안에 굳은 사례 포함), 새 `.c` 파일도 계속 생긴다.
- (a)는 포매터 문제만 빠르게 풀고 확장자 문제는 설정으로 메운다. (b)는 확장자 하나로 모든 도구를 맞추는 대신 이력과 백포트 비용을 낸다. (c)는 증가만 막고 기존 부채는 남긴다.
- 결정에 필요한 근거는 세 가지다. release 브랜치로 엔진 `.c` 파일을 cherry-pick하는 빈도, 대표 `.c` 파일에 대한 astyle/clang-format 출력 품질, 팀이 감당할 재포맷 diff 규모다.

### 관련 이슈

- [CBRD-26855](https://jira.cubrid.org/browse/CBRD-26855) (Open): 기여자용 포매팅 가이드 문서화다. 포매터 전환은 범위 밖으로 두고 있으므로, 이 Task의 결정에 따라 문서 내용(`clang-format` 사용 금지 안내, `indent` 우회 절차)이 바뀔 수 있다.
- [CBRD-23943](https://jira.cubrid.org/browse/CBRD-23943) (Open): 트리 전체에 `indent`를 한 번에 적용하자는 제안이다. 후보 (a)의 일괄 재포맷과 같은 비용 구조를 가지며, 현재 포매터로 진행하면 guard 밖 C++ 코드의 손상이 더 늘어난다. 이 Task의 결정에 따라 함께 정리한다.
- [CBRD-28409](https://jira.cubrid.org/browse/CBRD-28409) (Resolved): rename된 파일이 PR 검사를 건너뛰던 문제를 고쳤다. 후보 (b)의 전제다.
- CI cppcheck가 `.c`/`.h`를 C로 파싱하는 문제는 [CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952) 하위의 별도 Sub-task에서, 공개 헤더와 진짜 C TU의 링크 문제는 상위 Epic CBRD-29099의 다른 Sub-task에서 다룬다.

### Deliverables

- (a), (b), (c) 또는 그 조합 중 채택한 정책과 근거. 기각한 후보의 이유를 함께 남긴다.
- 진짜 C TU 6개의 처리 방침(유지 근거 문서화 또는 대체 방법).
- 채택한 정책을 구현할 후속 Sub-task 분할안(예: 포매터 설정 변경, 모듈별 rename, 신규 `.c` 금지 CI 검사, `.gitattributes`, `src/AGENTS.md` 규칙 갱신). `numeric_opfunc.c:45`의 죽은 분기는 상위 Epic의 소규모 결함 Sub-task에서 제거한다.
