# [OOS] 복합 인덱스 키 버퍼 크기를 int로 합산해, OOS 값의 합이 2GB를 넘으면 크기가 음수로 넘쳐 버퍼를 작게 잡을 수 있다

**한 줄 요약**: CUBRID/cubrid PR #8838(CBRD-27874)이 범위 밖으로 남기고 강제 머지 자동 확인이 "별도 이슈로 추적이 필요"하다고 남긴 항목으로, 복합 인덱스 키(midxkey) 버퍼 크기를 `int` 에 합산할 때 생길 수 있는 overflow를 다룬다.

## Issue Triage

**이슈 수행 목적**: 복합 인덱스 키를 만들 때 계산하는 버퍼 크기가 실제로 쓸 바이트 수보다 작아지지 않게 한다. 크기를 표현할 수 없으면 버퍼를 잘못 잡지 않고 문장 오류로 끝나야 한다.

**이슈 수행 이유**: `heap_attrinfo_generate_key()` 와 `heap_attrvalue_get_key()` 는 `int midxkey_size` 에 `recdes->length`, 키 헤더 크기, 키 속성마다의 OOS 값 길이(또는 추가된 컬럼의 기본값 길이)를 차례로 더한다. 덧셈에 overflow 검사가 없다. 문자열 값 하나는 최대 `DB_MAX_STRING_LENGTH`(0x3fffffff, 약 1GB)이므로, OOS 컬럼 두 개 이상으로 된 복합 인덱스에서 값 길이의 합이 `INT_MAX` 를 넘으면 합이 음수가 될 수 있다(코드로만 확인, 재현하지 않음). PR #8838 커밋 메시지에도 "The overflow of the midxkey size sum in int is not handled here."라고 남겼다.

**영향**: 크기가 음수가 되면 `midxkey_size > DBVAL_BUFSIZE` 가 거짓이 되어 4096바이트 스택 버퍼를 쓰고, 키 생성 함수에는 `MAX (midxkey_size, DBVAL_BUFSIZE)` = 4096이 전달된다. 키 생성의 쓰기 범위 검사는 debug 빌드에서만 동작한다(`heap_midxkey_key_get()` 의 주석 "buf_size bounds the writes in debug builds"). 따라서 release 빌드에서는 스택 버퍼 밖에 쓸 위험이 있다. 다만 한 행의 키 값 합이 2GB를 넘는 조건이 실제 SQL로 만들어지는지, 그 전에 다른 제한(행 크기, 키 크기, 메모리 할당)에서 막히는지는 확인하지 않았다. 발생 가능성과 실제 피해는 ANALYSIS에서 판단해야 한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 코드 근거

develop `0e61c6cdb8`(2026-12-14) 기준이다.

- `src/storage/heap_file.c:17680-17710` `heap_attrinfo_generate_key()`: `int midxkey_size = recdes->length;` 에 `or_multi_header_size (...)` 와 키 속성마다 `heap_midxkey_attr_extra_size (...)` 를 더한다.
- `src/storage/heap_file.c:17876-17894` `heap_attrvalue_get_key()`: 같은 방식으로 합산한다.
- `heap_midxkey_get_oos_extra_size()`(`:13612`)는 `std::size_t` 인 `ref.length ()` 를 `(int)` 로 바꿔 돌려준다. 값 하나는 `DB_MAX_STRING_LENGTH` 이하라 이 변환 자체는 잘리지 않지만, 합산은 넘칠 수 있다.
- 합이 `DBVAL_BUFSIZE`(4096, `btree.h:568`)보다 클 때만 `db_private_alloc (thread_p, midxkey_size)` 로 버퍼를 잡는다. 음수이면 스택 버퍼 `buf` 를 쓴다.
- 키를 쓰는 `heap_midxkey_key_get()`(`:17288`)과 `heap_midxkey_key_generate()`(`:17485`)는 `or_init (&buf, midxkey->buf, buf_size)` 로 쓰기 범위를 정하지만, 주석(`:17312`, `:17523`)대로 범위 검사는 debug 빌드에서만 한다.

### 배경

CBRD-27874(PR #8838, 2026-12-09 머지)는 같은 크기 계산 경로에서 VOT(가변 길이 컬럼 offset 표)를 범위 검사 없이 읽는 문제를 고쳤다. 크기 합산의 overflow는 그 PR 범위 밖으로 남겼고, 강제 머지 자동 확인 댓글이 별도 추적을 요청했다([댓글](https://github.com/CUBRID/cubrid/pull/8838#issuecomment-7554335376)).

### ANALYSIS에서 확인할 것

- 한 행에서 복합 인덱스 키 속성 값 길이의 합이 `INT_MAX` 를 넘을 수 있는가. 행 크기, 인덱스 키 크기, 통신 버퍼 등 다른 제한이 먼저 막는지 확인한다.
- 넘칠 수 있다면 합산을 64비트로 하고 상한을 넘으면 오류로 끝낼지, 키 생성 함수의 쓰기 범위 검사를 release에서도 켤지 결정한다.
- 함수 인덱스 경로(`OR_VALUE_ALIGNED_SIZE (fi_res)` 를 더하는 분기)도 같은 문제가 있는지 확인한다.

### 관련 이슈

- CBRD-27874: 같은 크기 계산 경로의 VOT 범위 검사(원 이슈, PR #8838)
- CBRD-27873: OOS 후속 후보 표. 4번 항목(`heap_recdes_get_oos_inline_stub()` 의 signed overflow)은 같은 종류의 정수 overflow지만 다른 함수다.
- CBRD-26565, CBRD-28254, CBRD-28255: 같은 midxkey 버퍼 크기 계산에서 OOS 값, DROP COLUMN 전 행, ADD COLUMN 기본값을 빠뜨려 버퍼를 넘어 쓰던 문제(모두 해결). 크기를 빠뜨린 문제이고, 이 이슈는 더한 값이 `int` 범위를 넘는 문제라 다르다.
