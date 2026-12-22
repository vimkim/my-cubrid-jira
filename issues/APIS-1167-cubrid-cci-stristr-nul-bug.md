# [CCI] stristr가 검색 문자열의 끝을 NUL이 아닌 문자 '0'과 비교해 잘못된 결과를 돌려준다

**한 줄 요약**: C/C++ 불일치 조사(CBRD-29099)에서 찾은 결함으로, `cubrid-cci`의 `stristr`가 `'\0'`을 써야 할 자리에 문자 `'0'`을 써서 `0`으로 시작하는 검색어와 빈 검색어를 잘못 처리하는 문제를 다룬다.

## Issue Triage

**이슈 수행 목적**: `cubrid-cci`의 `stristr`가 어떤 검색어에도 올바른 결과를 돌려주고 문자열 범위 밖을 읽지 않게 한다. 쓰지 않는 함수라면 제거하는 것도 목적에 맞는다.

**이슈 수행 이유**: 같은 결함이 엔진의 `src/base/porting.c`에서는 2022년 CBRD-24056에서 고쳐졌지만, `cubrid-cci`의 복사본에는 첫 커밋부터 지금까지 남아 있다. 현재 코드를 떼어 실행해 잘못된 결과와 범위 밖 읽기를 확인했다.

**영향**: 현재 확인된 사용자 영향은 없다. `cubrid-cci` 소스에는 이 함수를 부르는 곳이 없고, 리눅스 공유 라이브러리는 `cci_*` 함수만 내보낸다. 다만 앞으로 이 함수를 쓰는 코드는 오류 없이 틀린 결과를 받는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 후보는 엔진의 수정을 그대로 옮기는 것과, 호출부가 없는 함수를 제거하는 것이다.

---

## Description

`stristr(s, find)`는 대소문자를 구분하지 않고 `s`에서 `find`를 찾아 그 위치를 돌려주는 함수다. `cubrid-cci` develop `4a914085f324`(2026-12-10)의 [src/base/porting.c 1242-1265](https://github.com/CUBRID/cubrid-cci/blob/4a914085f3240893137725dca4e003a05df186fd/src/base/porting.c#L1242-L1265)는 검색어가 비었는지를 다음과 같이 검사한다.

```c
/* cubrid-cci: 문자 '0'(0x30)과 비교한다 */
if ((c = *find++) != '0')

/* 엔진 src/base/porting.c: NUL과 비교한다 */
if ((c = toupper (*find)) != '\0')
```

이 때문에 두 가지 경우가 잘못된다.

- **검색어가 `0`으로 시작할 때**: 검색을 건너뛰고 항상 `s`의 시작 위치를 돌려준다. 찾는 문자열이 없어도 찾은 것으로 보인다.
- **검색어가 비었을 때**: 검색을 건너뛰지 않는다. `find`가 이미 NUL 다음을 가리키므로 `strlen (find)`이 문자열 범위 밖을 읽는다.

엔진은 [CBRD-24056](https://jira.cubrid.org/browse/CBRD-24056)([PR #3087](https://github.com/CUBRID/cubrid/pull/3087))에서 이 비교와 `find++`의 위치를 함께 고쳤다. `'0'`만 `'\0'`으로 바꾸면 빈 검색어에서 `s`를 돌려주므로 두 문제가 모두 없어진다. `find++`의 위치까지 맞출지는 구현할 때 정한다.

### 사용 여부

- `cubrid-cci` 전체에서 `stristr`는 `porting.c`의 정의와 `porting.h`의 선언에만 나온다. 엔진 develop에도 호출부가 없다.
- 이전에는 `libcascci.so`가 이 함수를 내보내 엔진의 같은 이름 함수와 겹쳤다. `cubrid-cci` [PR #114](https://github.com/CUBRID/cubrid-cci/pull/114)(CBRD-27506)부터 버전 스크립트 [cci/cascci.map](https://github.com/CUBRID/cubrid-cci/blob/4a914085f3240893137725dca4e003a05df186fd/cci/cascci.map)이 `cci_*`만 내보내므로 리눅스에서는 더 이상 겹치지 않는다.
- 정적 라이브러리를 링크하는 외부 드라이버가 이 함수를 쓰는지는 확인하지 않았다.

## Test Build

`cubrid-cci` develop `4a914085f3240893137725dca4e003a05df186fd`의 `stristr`와 엔진 develop `cb3ff81e08fdf8fd2809d116639a43197172464e`의 `stristr`를 각각 떼어 작은 C 프로그램으로 컴파일했다. 드라이버 전체를 빌드해 시험한 것은 아니다.

## Repro

```c
stristr ("hello", "0x");
stristr ("a=0x10", "0X");
stristr ("hello", "");
```

## Expected Result

| 호출 | 결과(엔진 함수로 확인) |
|---|---|
| `stristr ("hello", "0x")` | `NULL` |
| `stristr ("a=0x10", "0X")` | `"0x10"` |
| `stristr ("hello", "")` | `"hello"` |

## Actual Result

| 호출 | 결과(`cubrid-cci` 함수) |
|---|---|
| `stristr ("hello", "0x")` | `"hello"` (없는 문자열을 찾았다고 함) |
| `stristr ("a=0x10", "0X")` | `"a=0x10"` (위치가 틀림) |
| `stristr ("hello", "")` | `NULL`. 힙에 할당한 빈 문자열로 실행하면 AddressSanitizer가 `strlen`에서 1바이트 `heap-buffer-overflow` 읽기를 보고한다. |

## Additional Information

- 이 결함은 C/C++ 불일치 정리 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099)에서 찾았다. 저장소가 달라 Epic과 [CBRD-29110](https://jira.cubrid.org/browse/CBRD-29110)의 범위에서 제외했다.
