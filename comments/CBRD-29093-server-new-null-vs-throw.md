본문의 "같은 코드가 빌드 모드에 따라 다르게 실패한다"는 항목의 범위를 측정한 결과를 덧붙입니다(develop `ee957d8b63`, `build_preset_debug_gcc`).

**측정 결과**

- 서버 TU 340개의 `g++ -E` 출력에서 `memory_wrapper.hpp` 의 `new` 매크로로 바뀐 new-expression은 70개 파일, 201곳입니다. 이 중 56개 파일, 157곳은 SA 또는 CS 라이브러리에도 같은 소스로 빌드됩니다. 같은 줄이 서버에서는 NULL을 돌려주고 SA/CS에서는 `std::bad_alloc` 을 던집니다.
- 많은 파일: `query_hash_join.c` 14곳, `db_json.cpp` 10곳, `page_buffer.c` 10곳, `log_manager.c` 9곳, `histogram_sampler_sr.cpp` 9곳.
- 헤더와 libstdc++ 안에서 매크로로 바뀐 `new` 는 0곳입니다. 서버에서 NULL 반환 방식은 `.c`/`.cpp` 본문에 직접 쓴 `new` 에만 적용됩니다.

**코드가 이미 두 방식을 함께 처리하는 사례**

- `src/base/lockfree_transaction_table.cpp:44-47`: 생성자가 `new descriptor[]` 의 NULL을 검사하고, "SA 처럼" 직접 `throw std::bad_alloc ()` 을 합니다. 호출자 `src/transaction/log_prior_inflight.cpp:172` 은 이 예외를 `catch` 로 받습니다. 그런데 서버 `new` 에는 짝이 되는 placement `operator delete` 가 없어서, 생성자가 예외를 던지면 `table` 객체 블록이 서버에서만 해제되지 않습니다.
- `src/query/query_hash_join.c:3556`: `try { bs->lanes = new hjoin_build_lane[1] (); } catch (const std::bad_alloc &)` 뒤에 `if (bs->lanes == NULL)` 검사가 다시 있습니다. 이 생성자는 예외를 던지지 않으므로 서버에서는 `catch` 에 도달하지 않고 NULL 검사만 동작합니다. SA에서는 반대로 `catch` 만 동작합니다.
- ASan 서버 빌드는 매크로를 끄므로(`memory_wrapper.hpp:63`), ASan으로 돌린 테스트는 운영 서버가 쓰는 NULL 반환 경로를 지나지 않습니다.

**참고**

- 201곳 중 NULL 검사나 `catch` 가 빠진 곳은 전수 확인하지 않았습니다. 파일별 목록이 필요하면 [CBRD-29124](https://jira.cubrid.org/browse/CBRD-29124) 조사에 넘기겠습니다.
- 같은 `operator new (size_t, const char *, int)` 는 C++17 정렬 오버로드가 없어 `alignas (64)` 객체 6곳에 16바이트 정렬 메모리를 줍니다. 위의 placement delete 누락과 함께 [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) 의 Sub-task [CBRD-29138](https://jira.cubrid.org/browse/CBRD-29138)에서 다룹니다. 이 Epic에서 "서버 `new` 를 예외를 던지게 바꾼다"를 고르면 두 작업이 같은 코드를 바꾸므로 함께 진행하는 것이 좋습니다.
