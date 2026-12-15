# [Bug][engine] 초기 할당·오류 경로의 미초기화 해제 및 realloc NULL 역참조 6건 수정

**한 줄 요약**: 엔진 각 모듈(base, object, query, session, storage, transaction)의 초기 실패·정리 경로에서 미초기화 포인터/값 해제 또는 realloc() NULL 역참조를 유발하는 결함 6건을 하나의 PR 단위로 수정한다.

## Issue Triage

**이슈 수행 목적**: OOM·초기화 실패·오류 복귀 경로에서 선언 시점 초기화 및 정리 조건을 보완해 쓰레기 포인터 해제와 NULL 역참조 크래시를 방지한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA와 Clang-Tidy가 검출한 초기 오류 정리 결함 중 개별 1~수 줄 수정으로 완결되는 6건을 소스 검증해 하나로 묶었다.

**영향**: 할당 실패, 복제 호스트 변수 오류, B-tree 적재 초기 실패, 로그 페이지 크기 탐색 중 realloc() 실패 시 서버 비정상 종료나 힙 손상을 일으킬 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

본 이슈는 `CUBRID/CUBRID` `develop` (`b6b1a0b827`) 정적 분석(`CBRD-28952`)에서 소스 검증으로 확인된 동일 모듈/패턴 결함 **6건**을 한 번의 PR 및 리뷰 단위로 묶어 수정하기 위한 번들 Sub-task다.

| # | 모듈 | 대상 함수 | 소스 위치 | 검출 도구 / 규칙 |
| --- | --- | --- | --- | --- |
| 1 | `base` | `or_install_btids_filter_pred(), or_install_btids_function_info()` | `src/base/object_representation_sr.c:1878, 4288` | Clang-SA (`core.uninitialized.Branch`) |
| 2 | `object` | `classobj_free_descriptor(), classobj_make_descriptor()` | `src/object/class_object.c:8080, 8085` | Clang-SA (`core.UndefinedBinaryOperatorResult`) |
| 3 | `query` | `do_replicate_statement()` | `src/query/execute_statement.c:18807` | Clang-SA (`core.uninitialized.Branch`) |
| 4 | `session` | `session_add_variable()` | `src/session/session.c:1324` | Clang-SA (`core.CallAndMessage`) |
| 5 | `storage` | `btree_load_index()` | `src/storage/btree_load.c:1867` | Clang-SA (`core.CallAndMessage`) |
| 6 | `transaction` | `la_find_log_pagesize()` | `src/transaction/log_applier.c:2942, 2943` | Clang-Tidy (`bugprone-suspicious-realloc-usage`) |

### 1. or_install_btids_filter_pred()와 or_install_btids_function_info()가 strdup 실패 경로에서 미초기화 포인터를 해제한다

1838행(`or_install_btids_filter_pred`)에서 `malloc (sizeof (OR_PREDICATE))`로 할당한 `filter_predicate->pred_stream`을 초기화하지 않은 상태에서 1846행 `strdup`이 실패하면 `err:`(1878행)로 이동해 `if (filter_predicate->pred_stream)` 분기 후 `free_and_init`을 호출한다. 같은 파일 4238행(`or_install_btids_function_info`)에서도 `fi_info->expr_stream`을 초기화하지 않아 4245행 `strdup` 실패 시 4288행에서 미초기화 포인터를 검사·해제한다.

- **대상 함수**: `or_install_btids_filter_pred(), or_install_btids_function_info()`
- **소스 위치**: `src/base/object_representation_sr.c:1878, 4288` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.uninitialized.Branch`)

### 2. classobj_make_descriptor() 실패 시 classobj_free_descriptor()가 미초기화 desc->name/valid를 해제한다

`classobj_make_descriptor()` 8111행에서 `desc`를 `malloc`으로 할당한 뒤 `desc->valid`는 8161행까지 초기화하지 않고 `desc->name`도 `comp == NULL`이면 초기화되지 않는다. 8139행(`classobj_make_desclist` 실패) 또는 8149행(`SM_VALIDATION` `malloc` 실패)에서 `classobj_free_descriptor(desc)`를 호출하면, 8080행(`desc->name != NULL`)과 8085행(`desc->valid != NULL`)이 미초기화 메모리를 검사해 잘못된 주소를 해제한다.

- **대상 함수**: `classobj_free_descriptor(), classobj_make_descriptor()`
- **소스 위치**: `src/object/class_object.c:8080, 8085` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.UndefinedBinaryOperatorResult`)

### 3. do_replicate_statement()의 호스트 변수 오류 경로에서 미초기화 repl_stmt.sys_prm_context를 free()한다

18457행의 `REPL_INFO_SBR repl_stmt;`는 초기화되지 않고 `repl_stmt.sys_prm_context`는 18776/18780행에서야 설정된다. `parser->host_var_count != 0`일 때 18723행(`sbr_text == NULL`) 또는 18752행(`nth >= parser->host_var_count`)에서 `goto end;`하면 18807행 `if (repl_stmt.sys_prm_context) free (repl_stmt.sys_prm_context);`가 미초기화 값을 검사·해제한다.

- **대상 함수**: `do_replicate_statement()`
- **소스 위치**: `src/query/execute_statement.c:18807` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.uninitialized.Branch`)

### 4. session_add_variable()이 var->name 할당 실패 시 미초기화 var->value로 pr_clear_value()를 호출한다

1290행 `var = (SESSION_VARIABLE *) malloc (sizeof (SESSION_VARIABLE));` 이후 `var->value`는 1308행까지 초기화되지 않는다. 1299행 `var->name = malloc (len + 1)`이 실패해 `goto error;`하면 1324행에서 미초기화 `var->value`를 인자로 `pr_clear_value (var->value);`를 호출한다.

- **대상 함수**: `session_add_variable()`
- **소스 위치**: `src/session/session.c:1324` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.CallAndMessage`)

### 5. btree_load_index()의 초기 오류 경로에서 미초기화 load_args->ovf_dir_entries를 해제한다

`load_args`는 초기화되지 않은 지역 변수 `load_args_info`를 가리킨다. 1356~1382행에서 `error:` 정리 블록이 사용하는 포인터들을 명시적으로 초기화하지만 `load_args->ovf_dir_entries`만 빠져 1601행에서야 `NULL`이 대입된다. 1504, 1525, 1553, 1559, 1585, 1594행 등에서 `goto error;`하면 1867행 `free_and_init (load_args->ovf_dir_entries);`가 쓰레기 포인터를 해제한다.

- **대상 함수**: `btree_load_index()`
- **소스 위치**: `src/storage/btree_load.c:1867` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.CallAndMessage`)

### 6. la_find_log_pagesize()가 realloc 포인터 덮어쓰기 직후 NULL 검사 없이 hdr_page->area를 역참조한다

2942행 `act_log->hdr_page = (LOG_PAGE *) realloc (act_log->hdr_page, act_log->db_logpagesize);`가 반환값을 임시 변수나 NULL 확인 없이 바로 대입하고, 2943행 `act_log->log_hdr = (LOG_HEADER *) act_log->hdr_page->area;`에서 즉시 역참조한다.

- **대상 함수**: `la_find_log_pagesize()`
- **소스 위치**: `src/transaction/log_applier.c:2942, 2943` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-Tidy (`bugprone-suspicious-realloc-usage`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 항목별 트리거 경로

- **(1) `src/base/object_representation_sr.c:1878, 4288`**: 필터 인덱스 또는 함수 인덱스 설치 중 `strdup`이 메모리 부족으로 NULL을 반환할 때 발생한다.
- **(2) `src/object/class_object.c:8080, 8085`**: `classobj_make_descriptor()` 수행 중 `classobj_make_desclist` 또는 `SM_VALIDATION` 할당이 실패할 때 발생한다.
- **(3) `src/query/execute_statement.c:18807`**: 호스트 변수를 포함한 문장 복제 중 18723행(OOM) 또는 18752행(`?` 개수 불일치) 오류 경로로 진입할 때 발생한다.
- **(4) `src/session/session.c:1324`**: `session_add_variable()`에서 `var->name` 할당이 메모리 부족으로 실패할 때 발생한다.
- **(5) `src/storage/btree_load.c:1867`**: `btree_load_index()`에서 1601행 도달 전 오류로 `goto error`를 탈 때 발생한다.
- **(6) `src/transaction/log_applier.c:2942, 2943`**: `act_log->db_logpagesize > LA_DEFAULT_LOG_PAGE_SIZE`일 때 `realloc()`이 OOM으로 NULL을 반환하면 2943행에서 즉시 크래시한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`
- Clang-Tidy: `clang-tidy -p build_preset_debug_gcc -checks='-*,bugprone-*' <source_file>`
