2026-12-11 QA 문의(`cbrd_28399` NOK)에 답변드립니다. 줄 번호는 develop `dd84074ab8` 기준입니다.
먼저 `cubrid-testcases-private-ex` PR #5758(`965d9268d`)로 TC를 신속히 수정해 주셔서 감사합니다. 수정해 주신 방향이 의도와 정확히 맞습니다.

1. fallback 경로를 TC가 검증하는 것이 의도에 맞는가

네, 맞습니다. PR #5758에서 적용해 주신 방식(문장 실행 동안 16384바이트와 12400/12404바이트를 함께 거부)이 CBRD-28399가 지키려던 성질을 지금 코드에서 검증하는 올바른 방법입니다.

- CBRD-28312 이후 서버 DML이 레코드 버퍼를 얻는 경로는 두 단계입니다(`src/storage/heap_pending_record.cpp:51-75`).
  - 스레드 scratch: 스레드에서 처음 쓸 때 `malloc (IO_MAX_PAGE_SIZE)`(16384바이트, `:59`)로 한 번 할당하고 스레드가 끝날 때까지 재사용합니다.
  - fallback: scratch 할당에 실패했거나 같은 스레드에서 이미 사용 중(예: FK cascade 중첩)이면 외부 버퍼 없이(`:74`) 레코드 크기만큼 할당합니다. 이 할당이 실패할 때 `ER_OUT_OF_VIRTUAL_MEMORY`로 문장이 끝납니다.
- scratch 할당 실패 자체는 오류가 아니라 fallback으로 넘어가는 정상 동작입니다. 따라서 사용자에게 오류로 드러나는 레코드 버퍼 할당 실패는 fallback 경로이며, CBRD-28399의 "할당 실패 시 문장만 실패하고 서버는 계속 동작" 성질은 이 경로에서 계속 검증해야 합니다.
- scratch는 스레드에 한 번 붙으면 남기 때문에 시나리오마다 새 서버를 띄우는 전제가 중요한데, `cbrd_28399.sh`의 `run_case()`가 매 시나리오마다 서버를 새로 기동·종료하고 있어 현재 구성이 안전합니다. 기대 메시지를 `unable to allocate 12400 memory bytes.`(ALTER는 12404)로 고정해 판정하는 방식도 16384바이트 거부가 다른 할당에 걸린 경우를 구분할 수 있어 좋습니다.

2. loaddb -C에 scratch를 적용하지 않은 것이 의도인가

네, 의도된 구조입니다. 현재 loaddb에 별도 버퍼 재사용을 적용할 계획은 없으므로 TC의 loaddb 시나리오는 지금처럼 12400바이트 단독 거부를 유지해 주시면 됩니다.

- server-side loaddb(`-C`)는 행마다 `heap_pending_record record;`(기본 생성자, scratch 미사용)를 만들고(`src/loaddb/load_server_loader.cpp:893`), 이를 큐(`m_recdes_collected`)에 옮겨 담아(`:940`) 최대 8MB까지 모은 뒤 한꺼번에 배치 삽입합니다(`:953-956`, CBRD-28259).
- 스레드 scratch는 `in_use` 표시로 스레드당 한 번에 한 레코드만 빌려 쓸 수 있어(`heap_pending_record.cpp:54`), 여러 행을 동시에 큐에 보관하는 loaddb 구조에는 맞지 않습니다.
- CBRD-28312의 범위도 서버 측 단일 행 DML 경로였으며, scratch 생성자는 `query_executor.c`(`:21819`, `:22050`)와 `locator_sr.c`(`:7050`, `:8087`, `:10305`, `:15203`, `:15743`)에서만 사용합니다.
