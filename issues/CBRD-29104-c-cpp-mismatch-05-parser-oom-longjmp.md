# [Parser] parser 메모리 부족 longjmp가 C++ 지역 객체의 소멸자를 건너뛰고, 메모리 부족이 계속되면 착지 코드가 자기 자신으로 다시 점프한다

**한 줄 요약**: parser는 노드나 문자열 블록 할당이 실패하면 `longjmp`로 `PT_SET_JMP_ENV` 지점까지 돌아가는데, 그 사이 프레임에 `std::unordered_map`, `std::string`, `std::function`을 가진 allocator, `string_buffer` 같은 C++ 지역 객체가 있어 소멸자가 실행되지 않는다. 같은 착지 코드가 메모리 부족이 계속될 때 자기 자신으로 다시 점프하는 C 수준 결함도 함께 정리하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: parser가 메모리 부족으로 컴파일을 중단할 때 C++ 지역 객체가 정상적으로 해제되고, 메모리 부족이 계속되어도 중단 처리가 끝나서 오류를 돌려주게 한다.

**이슈 수행 이유**: parser의 메모리 부족 처리는 `setjmp`/`longjmp`를 쓰는 C 설계다. `.c` 파일이 C++로 컴파일되면서 name resolution, semantic check, `SHOW CREATE TABLE` 생성, 함수 타입 검사 코드에 C++ 지역 객체가 들어왔고, 그 프레임들이 jump buffer가 걸린 구간 안에서 parser 할당을 부른다. C++에서는 이런 `longjmp`가 미정의 동작(UB)이다. 또 착지 코드는 jump를 비활성화하기 전에 노드를 할당하므로, 할당이 계속 실패하면 같은 지점으로 끝없이 다시 점프한다.

**영향**: `malloc`이 실패한 뒤에만 도달하므로 일반 운영에서 볼 가능성은 낮다(Medium). 발생하면 해당 요청에서 `std::function`, map 노드, `string_buffer` 메모리가 새고, 메모리 부족이 계속되면 그 요청을 처리하던 스레드가 CPU를 쓰며 끝나지 않는다. parser는 클라이언트 라이브러리(`libcubridcs`, `libcubridsa`)에만 들어가므로 CAS, csql, SA 유틸리티 프로세스가 해당하고 cub_server는 해당하지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. (ANALYSIS 후보: 메모리 부족을 sticky 오류 플래그로 바꾸고 반환 경로에서 확인하기, 또는 같은 경계에서 `std::bad_alloc`을 잡기. 후자는 [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093)과 방식을 맞춘다. 착지 코드는 최소한 `jmp_env_active`를 먼저 지운 뒤 오류를 기록한다.)

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task로, parser 메모리 부족 `longjmp`가 C++ 지역 객체를 건너뛰는 문제와 착지 코드의 재점프 결함을 다룬다. 기준은 `develop` `ee957d8b63`, GCC 11.5 `-std=c++17`, Linux x86-64이다.

| # | 모듈 | 대상 함수 | 소스 위치 | 근거/검출 도구 |
|---|---|---|---|---|
| 1 | parser | `pt_get_all_json_table_attributes_and_types()` | `src/parser/name_resolution.c:5195` | 코드 확인 (호출 체인 추적) |
| 2 | parser | `pt_normalize_path()` | `src/parser/semantic_check.c:11619-11627` | 코드 확인 |
| 3 | parser | `pt_make_query_show_create_table()` | `src/parser/parser_support.c:8608-8624` | 코드 확인 |
| 4 | parser | `pt_print_db_value()` | `src/parser/parse_tree_cl.c:2923-2924` | 코드 확인 |
| 5 | parser | `func_type::Node::invalid_arg_error()` | `src/parser/func_type.cpp:1292-1301` | 코드 확인 |
| 6 | parser | `PT_SET_JMP_ENV` 착지 코드 | `src/parser/parse_tree.h:92-108` | 코드 확인. C 수준 결함 |

### jump buffer와 longjmp 지점

- `PT_SET_JMP_ENV (parser)`(`parse_tree.h:92-108`)가 `setjmp (parser->jmp_env)`를 걸고 `jmp_env_active = 1`로 둔다. 사용 지점은 `pt_compile ()`(`compile.c:391`), `parser_parse_string_with_escapes ()`(`parse_tree_cl.c:2149`), `parser_parse_binary ()`(`:2232`), `parser_parse_file ()`(`:2293`), `mq_translate ()`(`view_transform.c:11210`), `meth_translate ()`(`method_transform.c:249`)다.
- `longjmp` 지점은 노드 블록 `malloc` 실패(`parse_tree.c:268`), 문자열 블록 `malloc` 실패(`parse_tree.c:379`), 출력 버퍼 할당 실패(`parse_tree_cl.c:574`, `:588`)다. 모두 `jmp_env_active`일 때만 점프한다.

### 1. C++ 지역 객체가 살아 있는 프레임 (C-5)

1. `pt_compile ()`(`compile.c:391`) → `pt_semantic_check ()` → `pt_resolve_names ()`(`semantic_check.c:14348`) → `pt_bind_spec_attrs ()`(`name_resolution.c:1160`) → `pt_get_attr_list_of_derived_table ()`(`:1179`) → `pt_get_all_json_table_attributes_and_types ()`(`:13175`, 정의 `:5180`). 이 함수는 `std::unordered_map<size_t, PT_NODE *> sorted_attrs;`(`:5195`)를 가진 채 `pt_name ()`(`:5205`) → `parser_new_node ()` → 노드 블록 할당 → `longjmp`(`parse_tree.c:268`)에 닿는다.
2. `pt_normalize_path ()`는 `std::string normalized_path;`(`semantic_check.c:11619`)를 가진 채 `parser_alloc ()`(`:11626`)를 부른다. 문자열 블록 할당이 실패하면 `parse_tree.c:379`에서 점프한다.
3. `parser_parse_string_with_escapes ()`(`parse_tree_cl.c:2149`)가 건 jump buffer 아래에서 문법 action(`csql_grammar.y:7509`)이 `pt_make_query_show_create_table ()`을 부른다. 이 함수는 `parser_block_allocator alloc (parser); string_buffer strbuf (alloc);`(`parser_support.c:8608-8609`)를 가진 채 `parser_new_node ()`(`:8624`)를 부른다. `parser_block_allocator`는 `std::bind`로 만든 `std::function` 두 개를 가진다(`parser_allocator.cpp:29-32`). 점프하면 이 객체들의 소멸자가 실행되지 않는다.
4. `pt_print_db_value ()`도 `parser_block_allocator`와 `string_buffer`(`parse_tree_cl.c:2923-2924`)를 가진다. jump buffer가 걸린 구간에서 호출되면 같은 문제가 생긴다.
5. `func_type::Node::invalid_arg_error ()`(`func_type.cpp:1292-1301`)는 기본 allocator(`malloc`)를 쓰는 `string_buffer` 두 개를 가진 채 `pt_cat_error ()` → `pt_record_error ()` → `parser_new_node ()`(`parse_tree_cl.c:2362`)를 부른다. 이 경로는 semantic check 중 `type_checking.c:13533`의 `func_type::Node funcNode (parser, node);`에서 들어온다. 이 파일은 `.cpp`이지만, C 설계인 parser `longjmp` 경계 안에서 호출된다는 점이 같다.

결과는 해당 요청에서 `std::function` 대상, map 노드, `string_buffer` 버퍼의 메모리 누수다. optimizer의 `longjmp`(`query_graph.c:551`, `:7211`)도 확인했으며, `src/optimizer/*.c`에는 C++ 객체가 없어 해당하지 않는다.

### 2. 착지 코드가 자기 자신으로 다시 점프한다 (C 수준 결함)

- `PT_SET_JMP_ENV`의 착지 코드(`parse_tree.h:94-103`)는 `pt_record_error (...)`로 "out of memory" 오류를 기록한 뒤에야 `(parser)->jmp_env_active = 0;`을 한다.
- `pt_record_error ()`는 먼저 `parser_new_node (parser, PT_ZZ_ERROR_MSG)`(`parse_tree_cl.c:2362`)로 노드를 할당한다. 메모리 부족이 계속되어 이 할당도 실패하면, `jmp_env_active`가 아직 1이므로 `parse_tree.c:268`이 같은 `jmp_env`로 다시 점프한다. 착지 코드가 다시 실행되고 같은 실패가 반복된다.
- `longjmp`는 스택을 되돌리므로 스택은 넘치지 않는다. 대신 `malloc`이 성공할 때까지 그 스레드가 CPU를 쓰며 루프를 돈다. 이 부분은 C로 컴파일해도 같은 기존 결함이며, 같은 코드를 고치게 되므로 함께 다룬다.

### 왜 C/C++ 불일치인가

- C에서 `longjmp`는 중간 프레임을 버릴 뿐이며, C 시절 parser 프레임에는 해제할 자원이 parser 블록 밖에 없었다. 착지 코드가 parser 블록을 통째로 정리하므로 이 설계가 성립했다.
- C++17 [csetjmp.syn]/2는 버려지는 프레임에 비자명한 소멸자를 가진 자동 객체가 있으면 `longjmp`를 UB로 정한다. `name_resolution.c`, `semantic_check.c`, `parser_support.c`, `parse_tree_cl.c`가 C++로 컴파일되면서 이 프레임들에 STL 컨테이너, `std::function`, `string_buffer`가 들어왔고, 이들은 parser 블록이 아니라 일반 힙을 쓴다. 착지 코드는 이 메모리를 알지 못한다.
- 컴파일러는 이를 진단하지 않는다.

### 관련 이슈

- [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093): C++ 예외가 C 에러코드 경계를 넘는 문제의 Epic이다. 메모리 부족이 계기라는 점과 "unwinding이 생략된다"는 축이 겹친다. 이 이슈는 `longjmp`가 원인이고 저쪽은 예외가 원인이므로 중복은 아니다. 다만 같은 parser 경로에서 `std::unordered_map`, `std::string`, `std::function`은 메모리 부족 때 `std::bad_alloc`을 던질 수도 있다. 수정 방식(오류 플래그 또는 예외)을 두 이슈가 함께 정하도록 조율을 권한다.

## Test Build

- `develop` `ee957d8b63`, GCC 11.5, Linux x86-64
- 근거는 소스 읽기와 호출 체인 추적이다. 실행 재현은 하지 않았다.

## Repro

제안 절차(미실행). 메모리 부족은 결정적으로 만들기 어려우므로 디버거로 블록 할당 실패를 흉내 낸다.

```bash
# csql -S 또는 클라이언트 프로세스를 gdb 아래에서 실행한다.
(gdb) break pt_get_all_json_table_attributes_and_types
(gdb) run
# JSON_TABLE 이 있는 질의를 실행해 중단점에 닿으면, 다음 노드 블록 할당이 실패하도록 만든다.
(gdb) break parse_tree.c:263
(gdb) continue
(gdb) set var block = 0          # malloc 결과를 NULL 로 바꿔 longjmp 경로를 탄다
(gdb) continue
```

재점프 결함은 착지 코드의 `pt_record_error ()` 안에서도 같은 방식으로 할당 결과를 NULL로 바꾸면 관찰할 수 있다.

## Expected Result

- 질의가 "out of memory" 오류로 끝나고, C++ 지역 객체가 할당한 메모리가 해제된다.
- 메모리 부족이 계속되어도 오류를 돌려주고 끝난다.

## Actual Result

- 예상(미실행): 질의는 "out of memory" 오류로 끝나지만 `sorted_attrs`의 map 노드가 해제되지 않는다(valgrind 또는 LeakSanitizer로 확인 가능). 착지 코드의 할당도 계속 실패하면 같은 `setjmp` 지점으로 반복해서 돌아와 끝나지 않는다.

## QA Scenario 판단

- `Not Required`를 권한다. 이 경로는 parser 블록 `malloc`이 실패한 뒤에만 열린다. QA 시나리오로는 메모리 부족을 결정적으로 만들 수 없고, 정상 경로의 외부 동작(SQL 결과, 오류 코드)은 수정 전후가 같다. 수정 확인은 할당 실패 주입을 쓰는 단위 테스트나 디버거 확인이 적합하다.
