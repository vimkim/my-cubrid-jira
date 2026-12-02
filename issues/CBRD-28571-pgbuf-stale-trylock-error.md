# [PGBUF] pgbuf_simple_fix가 남긴 ER_CSS_PTHREAD_MUTEX_TRYLOCK 오류가 같은 스레드의 이후 pgbuf_fix를 실패시킬 수 있다

**한 줄 요약**: PR #8804(CBRD-27630) 리뷰에서 develop에 이미 있는 결함으로 확인된 것으로, `pgbuf_simple_fix()` 가 BCB 뮤텍스 trylock 실패 오류를 지우지 않고 NULL을 돌려주면 같은 스레드가 나중에 수행하는 관계없는 `pgbuf_fix()` 의 버퍼 miss가 이 오래된 오류 때문에 실패할 수 있다. 이 이슈는 trylock 실패를 "마지막 오류"가 아닌 명시적인 방법으로 전달하여 이후 fix가 잘못 실패하지 않도록 하는 것을 다룬다.

## Issue Triage

**이슈 수행 목적**: BCB 뮤텍스 trylock 실패 여부를 스레드 오류 컨텍스트(`er_errid()`)가 아닌 명시적인 결과로 판단하여, 이전 호출이 남긴 오류 때문에 이후의 정상적인 페이지 fix가 실패하지 않게 한다.

**이슈 수행 이유**: develop `fc874e82ad81` 에서 `pgbuf_search_hash_chain()` 은 `PGBUF_BCB_TRYLOCK` 이 `EBUSY` 가 아닌 오류를 반환하면 `ER_CSS_PTHREAD_MUTEX_TRYLOCK` 를 설정하고 NULL을 돌려준다. `pgbuf_simple_fix(need_fix=false)` 는 이 NULL을 "버퍼에 없음"으로 돌려주고 오류를 그대로 남기며, 두 호출자(`file_manager.c`)도 오류를 지우지 않는다. 이후 같은 스레드의 `pgbuf_fix()` miss 경로에서 `pgbuf_claim_bcb_for_fix()` 가 `er_errid () == ER_CSS_PTHREAD_MUTEX_TRYLOCK` 로 방금 검색이 trylock 실패였는지 판단하므로, 남아 있는 오류 때문에 정상적인 miss도 실패로 처리된다. 소스에서 확인한 결함이며 런타임 재현은 하지 않았다.

**영향**: 발생 조건은 `pthread_mutex_trylock` 이 0이나 `EBUSY` 가 아닌 값을 반환하는 경우로, 일반 BCB 뮤텍스에서는 뮤텍스가 손상되었거나 유효하지 않을 때뿐이므로 매우 드물다. 발생하면 임시 파일 정리 중이던 트랜잭션의 이후 페이지 fix(예: `file_destroy` 의 `disk_unreserve_ordered_sectors`)가 현재 아무 문제가 없는데도 실패하고, 원래 실패 원인과 다른 위치에서 오류가 보고되어 진단이 어려워진다. 심각도는 낮으며 주로 오류 처리의 견고성 문제다. 실제 발생 사례, 발생 빈도, 적용 릴리스는 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 배경

페이지 버퍼는 페이지를 찾을 때 해시 체인을 검색한다. 이때 해시 버킷 뮤텍스(`hash_mutex`)를 잡은 상태에서 대상 BCB(Buffer Control Block, 버퍼 프레임 하나를 관리하는 구조체)의 뮤텍스를 `trylock` 으로 먼저 시도한다. 여기서 말하는 오류는 BCB 뮤텍스의 trylock 오류이며, 페이지 잠금(page lock)과는 관계가 없다.

`pgbuf_simple_fix()` 는 임시 파일 페이지를 래치 없이 짧게 확인하는 전용 경로다. develop에서는 임시 파일 정리 코드만 `need_fix=false` 로 호출하며, 페이지가 버퍼에 있으면 fcnt만 올려 돌려주고 없으면 NULL을 돌려준다.

### 확인한 코드 경로 (develop `fc874e82ad81`)

1. [`pgbuf_search_hash_chain()`](https://github.com/CUBRID/cubrid/blob/fc874e82ad819596628c9503d260dfd7b7b0756a/src/storage/page_buffer.c#L8404-L8408): `PGBUF_BCB_TRYLOCK` 결과가 `EBUSY` 가 아닌 오류이면 `er_set_with_oserror (ER_FATAL_ERROR_SEVERITY, ..., ER_CSS_PTHREAD_MUTEX_TRYLOCK, 0)` 을 호출하고, `hash_mutex` 를 잡은 채 NULL을 반환한다. `EBUSY` 는 `PGBUF_BCB_LOCK` 으로 기다리므로 NULL을 반환하지 않는다. 따라서 NULL 반환만으로는 "페이지 없음"과 "trylock 실패"를 구분할 수 없고, 호출자는 오류 컨텍스트로 둘을 구분한다.
2. [`pgbuf_simple_fix()`](https://github.com/CUBRID/cubrid/blob/fc874e82ad819596628c9503d260dfd7b7b0756a/src/storage/page_buffer.c#L2751-L2757): `if (!need_fix || er_errid () == ER_CSS_PTHREAD_MUTEX_TRYLOCK)` 에서 `need_fix=false` 이면 바로 `hash_mutex` 를 풀고 NULL을 반환한다. trylock 오류는 스레드 오류 컨텍스트에 그대로 남는다.
3. 두 호출자는 NULL을 "버퍼에 없는 페이지이므로 건너뜀"으로 처리하고 오류를 지우지 않는다.
   - [`file_sector_map_dealloc_temp()`](https://github.com/CUBRID/cubrid/blob/fc874e82ad819596628c9503d260dfd7b7b0756a/src/storage/file_manager.c#L4023-L4028): 임시 파일 destroy, 임시 파일 캐시 반환(temp cache put), 임시 파일 truncate에서 쓰인다.
   - [`file_destroy()` 의 임시 파일 분기](https://github.com/CUBRID/cubrid/blob/fc874e82ad819596628c9503d260dfd7b7b0756a/src/storage/file_manager.c#L4253-L4258): 파일 테이블 페이지를 정리한다.
4. [`pgbuf_claim_bcb_for_fix()`](https://github.com/CUBRID/cubrid/blob/fc874e82ad819596628c9503d260dfd7b7b0756a/src/storage/page_buffer.c#L9135-L9141): 같은 스레드의 이후 일반 `pgbuf_fix()` 가 해시 체인에서 페이지를 찾지 못하면(miss) 이 함수가 호출된다. 이 함수는 바로 앞 검색의 NULL이 trylock 실패였는지를 `er_errid () == ER_CSS_PTHREAD_MUTEX_TRYLOCK` 로 판단한다. 남아 있는 오류 때문에 조건이 참이 되어 `hash_mutex` 를 풀고 `retry=false` 로 NULL을 반환하고, [`pgbuf_fix()`](https://github.com/CUBRID/cubrid/blob/fc874e82ad819596628c9503d260dfd7b7b0756a/src/storage/page_buffer.c#L2421-L2430) 는 그대로 실패한다.

예를 들어 `file_destroy()` 가 임시 파일 페이지 정리 중 위 상태가 된 뒤 `disk_unreserve_ordered_sectors()` 에서 디스크 페이지를 fix하다 miss가 나면 실패한다. 같은 트랜잭션이 이 시점 이후 수행하는 다른 fix도 마찬가지다. 다만 그 사이에 다른 오류가 설정되거나 오류가 지워지면 남은 오류가 사라지므로, 실제로 실패하려면 다음 miss 전까지 오류 컨텍스트가 바뀌지 않아야 한다.

### 같은 판단 방식을 쓰는 다른 위치 (관련 관찰, 별도 검증 안 함)

다음 함수도 `hash_mutex` 를 푼 뒤 `er_errid () == ER_CSS_PTHREAD_MUTEX_TRYLOCK` 로 trylock 실패를 판단한다. 남아 있는 오류가 있으면 같은 방식으로 잘못된 분기를 탈 수 있다.

- [`pgbuf_copy_to_area()`](https://github.com/CUBRID/cubrid/blob/fc874e82ad819596628c9503d260dfd7b7b0756a/src/storage/page_buffer.c#L5277-L5280)
- [`pgbuf_copy_temp_page_to_area_and_discard()`](https://github.com/CUBRID/cubrid/blob/fc874e82ad819596628c9503d260dfd7b7b0756a/src/storage/page_buffer.c#L5386-L5389)
- [`pgbuf_copy_from_area()`](https://github.com/CUBRID/cubrid/blob/fc874e82ad819596628c9503d260dfd7b7b0756a/src/storage/page_buffer.c#L5492-L5495)

### 발생 조건과 심각도

- `pthread_mutex_trylock` 이 0이나 `EBUSY` 가 아닌 값(예: `EINVAL`)을 반환해야 한다. 일반 BCB 뮤텍스에서는 뮤텍스가 손상되었거나 유효하지 않은 경우에 해당하므로 매우 드물다.
- 그런 상황이라면 원래의 trylock 실패 자체가 더 큰 문제일 수 있다. 이 이슈의 결함은 그 오류가 "마지막 오류"로 남아 관계없는 이후 fix의 결과를 바꾼다는 점이다. 즉 마지막 오류를 출력 파라미터처럼 쓰는 오류 처리 방식의 견고성 문제다.
- 심각도는 낮다고 판단한다.

### PR #8804 와의 관계

이 결함은 [PR #8804](https://github.com/CUBRID/cubrid/pull/8804) (CBRD-27630, `pgbuf_simple_fix` 를 조회 전용으로 변경)가 만든 것이 아니다. develop에서도 `pgbuf_simple_fix(need_fix=false)` 가 같은 방식으로 오류를 남긴다. PR #8804 head `75fbefec84c2` 는 `pgbuf_simple_fix()` 를 조회 전용으로 바꾸면서 오류를 지우지 않고 NULL을 반환하는 동작을 그대로 유지하며, `pgbuf_claim_bcb_for_fix()` 의 같은 검사도 남아 있다(`page_buffer.c:9067-9072`). 리뷰에서는 PR 범위 밖의 별도 정리 대상으로 분류했다.

관련 이슈(참고용):

- CBRD-27630: PR #8804, `pgbuf_simple_fix` 실패 정리가 다른 스레드의 로딩 기록을 삭제할 수 있는 문제. 같은 함수를 다루지만 결함은 다르다.
- CBRD-28244: `qmgr_get_old_page_simple_fix()` 를 제거하여 `pgbuf_simple_fix(need_fix=true)` 호출자를 없앤 이슈.
- CBRD-26124: `pgbuf_simple_fix()` 를 도입한 이슈.
- CBRD-27559: 임시 파일 `file_destroy()` 가 섹터 반납 중 실패하는 다른 원인(page latch 대기 타임아웃)을 다룬다. 실패 위치는 비슷하지만 원인이 다르다.

### 근거 수준

- 소스 위치만으로 확인한 결과다(근거 수준 2). 런타임에서 재현하지 않았다.
- 재현하려면 장애 주입이 필요하다. 예를 들어 debug 빌드에서 `PGBUF_BCB_TRYLOCK` 이 한 번 `EINVAL` 을 반환하도록 강제한 뒤, 임시 파일 destroy 후 같은 스레드의 fix miss가 실패하는지 확인한다. 이 절차는 제안이며 실행하지 않았다.

### ANALYSIS에서 확인할 사항

- 방향 후보(확정된 설계 아님):
  - `pgbuf_search_hash_chain()` 이 trylock 실패를 명시적인 출력 플래그나 반환 코드로 알리고, `pgbuf_claim_bcb_for_fix()`, `pgbuf_simple_fix()`, `pgbuf_copy_*` 함수가 이를 사용하게 한다.
  - 또는 `pgbuf_simple_fix()` 호출자가 trylock 오류를 처리하거나 지운다.
- 위의 `pgbuf_copy_*` 세 위치가 실제로 남은 오류의 영향을 받는지 확인한다.
- trylock 실패를 오류로 반환해야 하는지, 아니면 `PGBUF_BCB_LOCK` 으로 대기해야 하는지 정한다.

### 완료 조건

- 이전 호출이 `ER_CSS_PTHREAD_MUTEX_TRYLOCK` 를 남긴 상태에서도 같은 스레드의 이후 `pgbuf_fix()` miss가 정상적으로 페이지를 읽는다.
- 실제 trylock 실패는 여전히 호출자에게 실패로 전달된다.
