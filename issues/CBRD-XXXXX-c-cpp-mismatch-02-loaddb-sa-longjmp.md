# [loaddb] SA 모드 loaddb가 잘못된 행으로 중단될 때 longjmp가 C++ bison parser 프레임을 건너뛴다

**한 줄 요약**: SA 모드 loaddb는 행 하나에서 데이터 오류가 나면 `ldr_abort ()`에서 `longjmp`로 `ldr_sa_load ()`까지 돌아가는데, 이 점프가 `std::vector` 스택을 가진 C++ bison parser 객체와 C++ 멤버 함수 프레임을 소멸자 호출 없이 건너뛴다. 일반 데이터 오류 경로에서 매번 일어나는 C++ 미정의 동작(UB)을 정리하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: SA 모드 loaddb가 데이터 오류로 중단될 때도 `cubload::parser`와 그 위의 C++ 프레임이 정상적으로 반환하거나 해제되게 한다. 그래서 중단 경로가 C++ 객체 수명 규칙을 어기지 않고, parser 스택 메모리와 driver/scanner 상태가 정리된 채로 끝나게 한다.

**이슈 수행 이유**: loaddb SA 로더의 `setjmp`/`longjmp` 중단 설계는 C yacc parser를 쓰던 시절의 것이다. 2018년 `3b1c362225`(CBRD-21654)에서 문법이 C++ bison `lalr1.cc` 스켈레톤으로 바뀌고 로더가 `.cpp`로 옮겨졌지만 `longjmp`는 그대로 남았다. C++에서는 `longjmp`를 throw/catch로 바꿨을 때 비자명한 소멸자가 호출될 자동 객체가 있으면 그 `longjmp`는 UB다. 이 경로는 메모리 부족이 아니라 값 변환 실패, 제약 위반 같은 평범한 행 오류에서 탄다.

**영향**: `loaddb -S`(SA 모드) 사용자와 이를 쓰는 QA 시나리오가 대상이다. 코드로 확인한 직접 결과는 parser 스택(`std::vector`)과 semantic value 메모리의 해제 누락, parse 도중 상태로 남는 scanner/driver다. 보통 중단 직후 프로세스가 끝나므로 지금 관측할 수 있는 결과는 leak 수준으로 본다. 크래시나 데이터 손상은 확인하지 않았다. 다만 UB이므로 컴파일러, 최적화 수준, bison 버전이 바뀌면 결과를 보장할 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. (ANALYSIS 후보: `ldr_abort ()`/`check_commit ()`이 중단 플래그만 세우고 반환하게 하고, 문법 action에서 그 플래그를 보고 `YYABORT`로 `parse ()`를 정상 반환시킨다. 예외로 바꾸는 방식은 [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093)과 조율한다.)

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task로, SA 모드 loaddb의 `longjmp` 중단 경로가 C++ parser 프레임을 건너뛰는 문제를 다룬다. 기준은 `develop` `ee957d8b63`, GCC 11.5 `-std=c++17`, Linux x86-64이다.

### 호출 체인 (코드로 확인)

1. `ldr_sa_load ()`가 적재 walk 직전에 `ldr_register_post_interrupt_handler ()`(`src/loaddb/load_sa_loader.cpp:6941`)로 `ldr_Jmp_buf_ptr = &ldr_Jmp_buf`(`:7071`)를 등록하고, `if (setjmp (ldr_Jmp_buf) != 0)`(`:6943`)을 건다. 정상 분기는 `ldr_Driver->parse (object_file);`(`:6972`)이다.
2. `cubload::driver::parse ()`(`src/loaddb/load_driver.cpp:85-96`)가 자동 객체 `parser parser (*this);`(`:93`)를 만들고 `parser.parse ()`를 호출한다.
3. 이 parser는 bison `lalr1.cc` 스켈레톤(`src/loaddb/load_grammar.yy:23`)으로 생성된 C++ 클래스다. 멤버 `stack_type yystack_`(빌드 시 생성되는 `load_grammar.hpp:527`)는 `cubload::stack<stack_symbol_type>`이고, 이 템플릿은 `std::vector`를 감싸며 생성자에서 `reserve (200)`을 한다(생성 파일 `stack.hh:47-58`).
4. 문법 action이 행마다 `sa_object_loader::process_line ()`(`load_grammar.yy:504, 510`)과 `finish_line ()`(`:253, 297`)을 호출한다.
5. 오류가 있으면 이 멤버 함수들이 `ldr_abort ()`를 부른다.
   - `finish_line ()`의 `error_exit:`(`load_sa_loader.cpp:1282-1310`): 행의 `err_count`가 0이 아니거나 `err != NO_ERROR`이면 `ldr_abort ()`. 값 변환 실패, 필수 속성 누락, insert/flush 실패가 모두 여기로 온다.
   - `process_line ()`(`:1027-1032`, `:1036-1044`)과 `process_binary_line ()`(`:1059-1091`)도 같은 방식이다.
6. `ldr_abort ()`(`:7162-7176`)가 `db_abort_transaction ()`과 post-interrupt 콜백을 부른 뒤 `longjmp (*ldr_Jmp_buf_ptr, 1);`(`:7174`)로 1의 `setjmp`로 돌아간다. 사용자 인터럽트 경로인 `check_commit ()`(`:5050-5052`)도 같은 버퍼로 `longjmp`한다.

건너뛰는 프레임은 `driver::parse ()`(자동 객체 `parser`), bison `parser::parse ()`(그 안의 자동 `stack_symbol_type` 값들), `sa_object_loader` 멤버 함수들이다. `parser`의 소멸자는 호출되지 않으므로 `yystack_`의 `std::vector` 버퍼와 스택에 남은 symbol 값의 소멸자가 실행되지 않는다.

### 일반 데이터 오류 경로인 이유

- 기본 실행(`--load-only` 없음)은 파일을 두 번 읽는다. 첫 번째 syntax-check walk(`validation_only`)에서는 아직 jump 버퍼가 등록되지 않아 `ldr_abort ()`가 `longjmp` 없이 반환한다(`:1288-1291` 주석). 또 이 walk는 클래스를 해석하지 않으므로 속성 domain을 모른다(`:2810-2813` 주석).
- 따라서 값의 domain 변환 실패, 제약 위반처럼 클래스 정보가 있어야 알 수 있는 오류는 두 번째 적재 walk에서 처음 드러나고, 그때는 jump 버퍼가 등록되어 있다. `--error-control-file`로 무시하지 않은 행 오류 하나가 곧 `longjmp`다.
- `ldr_abort ()` 호출 지점은 이 밖에도 `:2082`(`ldr_internal_error`), `:5208`, `:5288-5361`, `:5474`, `:5809`, `:6283`, `:6422`, `:7310`에 있다.

### 왜 C/C++ 불일치인가

- C에서 `longjmp`는 중간 프레임을 그냥 버린다. C yacc parser 시절(`3b1c362225` 이전 `src/executables/loader.c`, `loader_grammar.y`)에는 버려지는 프레임에 소멸자가 있는 객체가 없었다. 그래서 이 설계는 leak은 있어도 언어 규칙 위반은 아니었다.
- C++17 [csetjmp.syn]/2: `setjmp`/`longjmp` 쌍을 `catch`/`throw`로 바꿨을 때 자동 객체의 비자명한 소멸자가 호출될 상황이면 그 `longjmp`는 UB다. CBRD-21654에서 문법을 C++ bison으로 바꾸고 로더를 C++ 클래스(`sa_object_loader`)로 감싸면서, 같은 `longjmp`가 이 조건에 해당하게 되었다.
- 컴파일러는 이를 진단하지 않는다. GCC는 `setjmp` 이후 수정된 지역 변수에 대한 `-Wclobbered` 정도만 경고한다.

### 관측 가능한 결과와 형식상 UB의 구분

| 구분 | 내용 | 상태 |
|---|---|---|
| 형식상 UB | 위 호출 체인 자체. 컴파일러가 소멸자 호출을 전제로 최적화하면 결과를 보장할 수 없다 | 코드로 확인 |
| 메모리 해제 누락 | `yystack_`의 `std::vector` 버퍼(생성 시 200칸 `reserve`), 스택에 남은 symbol 값 | 코드로 추정. valgrind, ASan으로 미실행 |
| 상태 오염 | scanner 입력, `semantic_helper` 상태가 parse 도중 상태로 남는다. 점프 뒤에는 통계 출력과 종료 처리만 하므로 현재 재사용 경로는 찾지 못했다 | 코드로 확인 |
| 크래시, 데이터 손상 | 확인하지 않음 | 미확인 |

### 관련 이슈

- 상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)
- [CBRD-28002](https://jira.cubrid.org/browse/CBRD-28002) (Fixed): SA 모드의 두 단계(문법 검사, 적재) 구조에서 1단계 오류 메시지가 반복되던 문제다. 2단계가 첫 오류에서 트랜잭션을 abort하고 끝난다는 동작을 함께 기록했는데, 이 이슈는 그 abort가 지나가는 `longjmp` 경로를 다룬다. 중복은 아니다.
- [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093): C++ 예외가 C 에러코드 경계를 넘는 문제의 Epic이다. 이 이슈와 "unwinding이 생략된다"는 축은 같지만 원인이 다르다. 저쪽은 예외, 이쪽은 `longjmp`이므로 중복이 아니다. 수정 방식을 예외로 정하면 저쪽과 조율한다.

## Test Build

- `develop` `ee957d8b63`, GCC 11.5, Linux x86-64 (CMake preset Debug)
- 이 이슈의 근거는 소스 읽기와 생성된 parser 헤더 확인이다. 아래 Repro는 실행하지 않은 제안이다.

## Repro

제안 절차(미실행). 값 변환 실패가 적재 walk에서만 드러나는 점을 이용한다.

```bash
cubrid createdb --db-volume-size=128M testdb en_US
csql -S -u dba testdb -c "CREATE TABLE t (a INT PRIMARY KEY, b INT);"
cat > t.unl <<'EOF'
%class t (a b)
1 1
2 'abc'
3 3
EOF
valgrind --leak-check=full --show-leak-kinds=all \
  cubrid loaddb -S -u dba -d t.unl testdb 2> valgrind.log
```

ASan 빌드가 있으면 valgrind 대신 그 빌드의 `loaddb`를 그대로 실행해 LeakSanitizer 보고를 본다.

## Expected Result

- loaddb가 2행의 변환 오류를 보고하고 트랜잭션을 롤백한 뒤 종료한다(현재 동작과 같다).
- 중단 경로에서 `cubload::parser`와 C++ 프레임이 정상 반환하거나 해제되어, `cubload::parser::parse` 또는 `std::vector` 할당에서 시작하는 leak 보고가 없다.

## Actual Result

- 예상(미실행): 사용자에게 보이는 출력은 Expected와 같다. valgrind 또는 LeakSanitizer에는 `cubload::parser` 생성/`parse ()` 경로의 `std::vector` 할당이 definitely lost 또는 possibly lost로 남을 것으로 예상한다. 이 leak 보고가 이 UB를 밖에서 관측할 수 있는 유일한 신호로 보인다.
