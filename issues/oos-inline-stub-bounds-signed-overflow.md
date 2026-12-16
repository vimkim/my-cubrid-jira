# [OOS] OOS stub 위치 검사의 정수 overflow로 손상된 레코드가 레코드 밖 주소를 통과시킨다

**한 줄 요약**: PR #8299 리뷰에서 나온 후속 후보(CBRD-27873의 4번)로, 손상된 heap 레코드의 offset이 `INT_MAX` 근처일 때 OOS stub 경계 검사가 정수 overflow로 통과해 레코드 밖 주소를 돌려주는 문제를 다룬다.

## Issue Triage

**이슈 수행 목적**: 손상된 offset이 어떤 값이어도 `heap_recdes_get_oos_inline_stub()` 이 레코드 안에 있는 stub만 돌려주고, 나머지는 오류로 거부하게 한다.

**이슈 수행 이유**: 이 함수는 OOS stub(행 안에 남는 24바이트 OOS 참조)을 읽는 여러 경로가 공통으로 쓰는 경계 검사다. 검사식의 `int` 덧셈과 뺄셈이 넘치면 검사가 통과한다. develop의 함수 본문을 떼어 내 실행한 결과, 16바이트 레코드에서 약 2GB 떨어진 주소를 `NO_ERROR` 와 함께 돌려주었다.

**영향**: 호출자가 이 주소를 읽거나 쓰면 잘못된 메모리 접근으로 서버가 비정상 종료할 수 있다. 조건은 4바이트 offset을 쓰는 레코드의 offset 두 개가 특정 값으로 손상된 경우다. 정상 SQL로 만들어지는 경로는 찾지 못했고, 실제 서버에서는 재현하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. CBRD-27873에 적힌 수정식만으로는 부족하다는 점을 아래에 적었다.

---

## Description

가변 길이 컬럼의 위치는 레코드 앞부분의 VOT(가변 offset 표)에 저장된다. `heap_recdes_get_oos_inline_stub()` 은 VOT에서 stub의 시작 offset(`this_offset`)과 끝 offset(`next_offset`)을 읽고, stub이 레코드 안에 있는지 검사한 뒤 주소를 돌려준다.

develop `5ec2446b1c` 의 검사식은 다음과 같다([heap_file.c:13119-13120](https://github.com/CUBRID/cubrid/blob/5ec2446b1cd5f042a22b5f7e7607c6dfed1d9d5c/src/storage/heap_file.c#L13119-L13120)).

```c
if (this_offset < (location + 2) * offset_size || next_offset - this_offset != OR_OOS_INLINE_SIZE
    || header_size + next_offset > recdes->length)
```

세 값은 모두 `int` 이고, 4바이트 offset은 손상된 값이 그대로 들어온다. 다음 두 경우에 overflow로 검사가 통과한다.

| 경우 | `this_offset` | `next_offset` | 넘치는 식 |
|---|---:|---:|---|
| 1 | 2147483620 | 2147483644 | `header_size + next_offset` 이 음수가 되어 레코드 길이보다 작다고 판정한다. |
| 2 | 2147483644 | -2147483628 | `next_offset - this_offset` 이 넘쳐 24가 되고, 음수인 `next_offset` 은 길이 검사도 통과한다. |

경우 1은 PR #8299 리뷰에서 나왔고, 경우 2는 이 이슈를 준비하면서 확인했다.

CBRD-27873에는 덧셈을 없앤 `next_offset > recdes->length - header_size` 로 고칠 수 있다고 적었다. 이 식은 경우 1만 막고 경우 2는 그대로 통과시킨다. 두 offset의 대소 관계(`next_offset < this_offset`)도 먼저 거부하면 두 경우를 모두 막는다. ANALYSIS에서 검토할 후보이며, 엔진 코드에는 적용하지 않았다.

이 함수는 OOS 값 읽기([heap_file.c:13233](https://github.com/CUBRID/cubrid/blob/5ec2446b1cd5f042a22b5f7e7607c6dfed1d9d5c/src/storage/heap_file.c#L13233)), 복합 인덱스 키 크기 계산([heap_file.c:14010](https://github.com/CUBRID/cubrid/blob/5ec2446b1cd5f042a22b5f7e7607c6dfed1d9d5c/src/storage/heap_file.c#L14010)), 복제 레코드의 OID 보정([locator_sr.c:18840](https://github.com/CUBRID/cubrid/blob/5ec2446b1cd5f042a22b5f7e7607c6dfed1d9d5c/src/transaction/locator_sr.c#L18840)) 등에서 호출한다.

## Test Build

- develop `5ec2446b1cd5f042a22b5f7e7607c6dfed1d9d5c` 소스
- 같은 검사식은 OOS를 develop에 넣은 PR #7990(`68a9c7766f`)부터 있다. 릴리스된 버전은 확인하지 않았다.

## Repro

`heap_recdes_read_var_offsets()` 와 `heap_recdes_get_oos_inline_stub()` 의 본문을 그대로 복사하고, 헤더 크기(8)와 offset 크기(4) 매크로만 고정값으로 바꾼 독립 프로그램으로 실행했다. 서버나 DB를 이용한 재현은 하지 않았다.

1. 길이 16바이트인 레코드를 만든다(헤더 8바이트, 4바이트 offset 두 개).
2. 첫 offset에 OOS flag를 붙이고, 위 표의 두 경우를 각각 넣는다.
3. `heap_recdes_get_oos_inline_stub (&record, 0, &stub)` 을 호출한다.

## Expected Result

두 경우 모두 `ER_FAILED` 를 반환하고 `stub` 은 NULL이다. 정상 레코드의 결과는 바뀌지 않는다.

## Actual Result

GCC 11.5의 `-O0` 과 `-O2` 에서 결과가 같았다.

| 입력 | develop | 덧셈만 없앤 수정 | 대소 관계도 검사한 수정 |
|---|---|---|---|
| 정상 stub, 길이 40 | `NO_ERROR` | `NO_ERROR` | `NO_ERROR` |
| 1바이트 잘린 stub, 길이 39 | `ER_FAILED` | `ER_FAILED` | `ER_FAILED` |
| 경우 1, 길이 16 | `NO_ERROR`, 2147483628바이트 밖 | `ER_FAILED` | `ER_FAILED` |
| 경우 2, 길이 16 | `NO_ERROR`, 2147483652바이트 밖 | `NO_ERROR`, 2147483652바이트 밖 | `ER_FAILED` |

signed overflow는 C/C++에서 정의되지 않은 동작이므로 컴파일러와 옵션에 따라 결과가 달라질 수 있다.

## Definition of done

- 경우 1과 경우 2의 레코드를 오류로 거부한다.
- 정상 stub과 잘린 stub의 기존 판정을 유지한다.
- 네 입력을 OOS 단위 테스트로 확인한다.

## Additional Information

- 출처: [PR #8299 리뷰 보고서](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-27785/CBRD-27785-pr8299-adversarial-review_f8114e432_claude.md), 후보 목록 CBRD-27873
- CBRD-27874(PR #8838): VOT를 읽기 전의 경계 검사를 고쳤다. 이 검사식은 바꾸지 않았다.
- CBRD-27877: OOS가 아닌 일반 가변 컬럼 reader의 경계 검사를 다룬다.
- CBRD-28910: 복합 인덱스 키 크기 합산의 `int` overflow를 다룬다. 함수와 발생 조건이 다르다.
