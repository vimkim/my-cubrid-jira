[AI 작성] 이 이슈의 완료 조건 중 "GCC 11.5 `-Werror` Release 빌드 통과"에 bison 3.7.4 조합의 실패도 포함해 주시기를 요청드립니다.

RHEL 9 기본 패키지인 GCC 11.5와 bison 3.7.4로 Release 빌드를 하면, bison이 생성한 `csql_grammar.c` 에서 빌드가 멈춥니다.

```text
csql_grammar.c:441:53: error: 'yyrhsloc' may be used uninitialized [-Werror=maybe-uninitialized]
```

- 원인: `yyresolveLocations()` 안에서 `YYLLOC_DEFAULT` 가 읽는 배열을 GCC가 초기화되지 않았다고 잘못 판단합니다. 실제로는 배열을 채운 뒤에 읽으므로 오탐입니다.
- 확인: develop `637375a93c` 의 `csql_grammar.c` 를 Release 플래그로 컴파일한 결과입니다.

| bison | GCC 11.5 | GCC 14.2 |
|---|---|---|
| 3.0.5 (`docs/install_build_requirements.md` 가 안내하는 버전) | 통과 | 통과 |
| 3.7.4 (RHEL 9 기본) | 실패 | 통과 |

- 재현: GCC 11.5에서 `cmake` 에 `-DCMAKE_BUILD_TYPE=RelWithDebInfo -DBISON_EXECUTABLE=/usr/bin/bison` 을 주고 빌드합니다.
- 한계: 전체 빌드에서 컴파일 오류가 난 파일은 `csql_grammar.c` 뿐이었습니다. 다만 이 파일이 필요한 나머지 대상은 빌드되지 않았으므로, 고친 뒤에 다른 오류가 더 나올 수 있습니다.

CBRD-28818과 [PR #9436](https://github.com/CUBRID/cubrid/pull/9436)은 bison 3.0.5를 기준으로 하며, 이 실패는 고치지 않습니다.

추가할 완료 조건 제안: RHEL 9 기본 bison 3.7.4를 써도 GCC 11.5 Release `-Werror` 빌드가 통과한다.

이 이슈에서 다루기 어렵다면 알려 주세요. 별도 이슈로 등록하겠습니다.
