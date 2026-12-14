# [매뉴얼] cubrid spacedb -p 출력에 추가된 OOS 행 반영과 spacedb client/server 호환성 안내

**한 줄 요약**: CUBRID 엔진 PR #8963(CBRD-27350)이 `cubrid spacedb -p` 의 파일 용도별 출력에 `OOS` 행을 추가해, 강제 머지 자동 확인이 별도로 필요하다고 남긴 매뉴얼 출력 예제 갱신과 릴리스 노트 안내를 다루는 이슈다.

## Issue Triage

**이슈 수행 목적**: 관리자 안내서의 `cubrid spacedb -p` 출력 예제와 설명이 11.5(guava)의 실제 출력과 일치하게 한다. 릴리스 노트에는 OOS 행 추가와 client/server 버전 조합 제약을 안내한다.

**이슈 수행 이유**: CBRD-27350(엔진 develop `a2e7633c6e`, 2026-12-09)부터 `cubrid spacedb -p` 는 `INDEX`, `HEAP`, `OOS`, `SYSTEM`, `TEMP`, `-`(합계) 순서로 출력한다. OOS(Out-of-row Overflow Storage)는 큰 가변 길이 컬럼 값을 heap 레코드 밖의 OOS 파일에 저장하는 11.5 기능이고, 이전에는 OOS 파일 공간이 `HEAP` 에 합산되었다. 현재 매뉴얼(CUBRID/cubrid-manual develop `fe09d042`)의 예제는 `INDEX`/`HEAP`/`SYSTEM`/`TEMP` 네 행만 보여 준다.

**영향**: 사용자는 매뉴얼에 없는 `OOS` 행의 의미를 알 수 없고, 이전 버전과 비교할 때 `HEAP` 값이 줄어든 이유를 오해할 수 있다. 출력 형식을 파싱하는 스크립트나 도구(예: CMS, TOOLS 쪽 별도 이슈)도 영향을 받는다. 또 spacedb의 client/server 응답에는 항목 수나 버전이 없어, OOS 항목이 있는 client와 없는 server(또는 반대) 조합은 지원하지 않는다(PR #8963 본문 명시). 이 제약이 안내되지 않으면 서로 다른 버전의 client로 원격 서버에 `spacedb` 를 실행한 사용자가 잘못된 값이나 오류를 보고 원인을 찾기 어렵다.

**이슈 수행 방안**: TBD - 반영할 위치와 문구는 매뉴얼 담당자가 정한다. 아래에 반영 후보 위치를 적는다.

---

## AI-Generated Context

## Description

### 반영할 곳(안)

- 관리자 안내서 `spacedb` 절의 `-p, --purpose` 출력 예제: `ko/admin/admin_utils.rst:817-829`, `en/admin/admin_utils.rst:822-834`(develop `fe09d042` 기준). `HEAP` 다음에 `OOS` 행을 넣고, `OOS` 가 OOS 파일(큰 컬럼 값의 out-of-row 저장 공간)이라는 설명을 덧붙인다.
- 같은 절의 `-p` 설명 문장: 파일 용도 목록에 OOS를 추가한다.
- 11.5 릴리스 노트: `spacedb -p` 에 `OOS` 행이 추가되었고 OOS 공간이 더 이상 `HEAP` 에 포함되지 않는다는 점, 그리고 OOS 행이 없는 이전 버전의 server(또는 client)와 섞인 client/server 조합에서는 `spacedb` 를 지원하지 않는다는 점

### 엔진 근거

- `src/executables/util_cs.c:1003-1005`(엔진 develop `0e61c6cdb8`): 행 라벨 `"INDEX", "HEAP", "OOS", "SYSTEM", "TEMP", "-"`
- `src/storage/storage_common.h:594-603`: `SPACEDB_FILE_TYPE` 에 `SPACEDB_OOS_FILE` 추가
- PR #8963 본문: "응답에 항목 수나 버전이 없으므로 client 와 server 는 같은 소스로 빌드되어야 합니다. `SPACEDB_FILE_COUNT` 가 다른 client/server 조합은 지원하지 않습니다."

출력 예제의 실제 수치는 OOS 컬럼이 있는 데이터베이스로 다시 뽑아야 한다. 이번에 실행 예제는 만들지 않았다.

### 관련 이슈

- CBRD-27350: `cubrid spacedb` 에 OOS 카테고리 추가(엔진, PR #8963)
- CMS dbspaceinfo의 OOS 행 처리: TOOLS 쪽 별도 이슈(초안 `TOOLS-XXXXX-cms-dbspaceinfo-oos-row.md`)
