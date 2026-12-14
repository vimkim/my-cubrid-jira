2026-12-11 QA 문의(`cbrd_28399` NOK)에 답변드립니다. 줄 번호는 develop `0e61c6cdb8`(2026-12-14) 기준입니다. TC 수정은 [CBRD-28826](https://jira.cubrid.org/browse/CBRD-28826)(seems-broken, Relates CBRD-28312)에서 진행하면 됩니다.

**1. fallback 경로를 TC가 검증하는 것이 의도에 맞는가**

네, 맞습니다. 제안하신 방식(문장 실행 동안 16384바이트와 12400/12404바이트를 함께 거부)이 CBRD-28399가 지키려던 성질을 지금 코드에서 검증하는 방법입니다.

- CBRD-28312 이후 서버 DML이 레코드 버퍼를 얻는 경로는 두 단계입니다(`src/storage/heap_pending_record.cpp:51-75`).
  - 스레드 scratch: 스레드에서 처음 쓸 때 `malloc (IO_MAX_PAGE_SIZE)`(16384바이트, `:59`)로 한 번 할당하고, 스레드가 끝날 때까지 다시 씁니다.
  - fallback: scratch를 할당하지 못했거나 같은 스레드에서 이미 쓰고 있으면, 외부 버퍼 없이(`:74`) 레코드 크기만큼 할당합니다. 이 할당이 실패하면 문장이 `ER_OUT_OF_VIRTUAL_MEMORY` 로 끝납니다.
- scratch 할당 실패는 오류가 아니라 fallback으로 넘어갑니다. 그래서 사용자에게 오류로 보이는 할당 실패는 fallback의 레코드 크기 할당뿐이고, CBRD-28399의 "할당 실패 시 문장만 실패하고 서버는 계속 동작"은 이제 이 경로에서 성립해야 합니다. 두 크기를 함께 거부해야 이 경로에 닿습니다.
- 주의할 점: scratch는 스레드에 한 번 붙으면 남습니다. 같은 worker 스레드가 앞선 문장에서 이미 scratch를 받았다면 16384바이트 거부는 효과가 없고 12400바이트 요청도 생기지 않아 문장이 성공합니다. CBRD-28826에 첨부된 shim 로그에서는 대조군 문장 실행 중에 `malloc 16384` 가 보여, 현재 TC 구성에서는 문장이 scratch를 처음 받는 스레드에서 도는 것으로 보입니다. 확인하신 5회 이상의 결과와도 맞습니다. 다만 이 전제가 깨지면 TC가 다시 NOK가 될 수 있으니, 시나리오마다 서버를 다시 띄우는지 확인해 주시면 좋겠습니다.
- 기대 메시지를 "unable to allocate 12400 memory bytes."(ALTER는 12404)로 고정해 판정하는 지금 방식이 좋습니다. 16384바이트 거부가 다른 할당에 걸려 다른 오류로 끝나는 경우를 구분할 수 있습니다.

(확인 필요: fallback 경로를 CBRD-28399 회귀 검증 대상으로 계속 둘지는 vimkim 결정 사항. 권장 답은 위와 같이 "유지"입니다.)

**2. loaddb -C에 scratch를 적용하지 않은 것이 의도인가**

네, 의도된 구조입니다. 지금은 적용할 계획이 없으니 TC의 loaddb 시나리오는 지금처럼 12400바이트 거부를 유지하시면 됩니다.

- server-side loaddb(`-C`)는 행마다 `heap_pending_record record;`(기본 생성자, scratch 없음)를 만들고(`src/loaddb/load_server_loader.cpp:893`), 그 레코드를 큐에 옮겨 담아(`:940`) 최대 8MB까지 모은 뒤 한꺼번에 넣습니다(`:953-956`, CBRD-28259의 batch insert).
- scratch는 스레드마다 하나이고 `in_use` 표시로 한 번에 한 레코드만 쓸 수 있습니다(`heap_pending_record.cpp:54`). 여러 행을 동시에 들고 있는 loaddb에는 맞지 않아, 각 행이 자기 버퍼를 가져야 합니다.
- CBRD-28312의 범위도 "서버 측 INSERT·UPDATE의 행마다 할당"이었습니다. scratch를 쓰는 생성자는 `query_executor.c`(`:21844`, `:22075`)와 `locator_sr.c`(`:15203`, `:15743`)에서만 부릅니다.

(확인 필요: loaddb에 별도 버퍼 재사용을 넣을 계획이 없는지 vimkim 확인. 권장 답은 "계획 없음"입니다.)
