# [CMS] cubrid spacedb에 OOS 행이 추가된 뒤 dbspaceinfo가 OOS 행을 건너뛰어, HEAP 사용량이 OOS만큼 줄어 보이고 OOS 공간은 표시되지 않는다

**한 줄 요약**: CUBRID 엔진 PR #8963(CBRD-27350)이 `cubrid spacedb -p` 출력에 `OOS` 행을 새로 넣었는데, CMS `cm_cmd_exec.cpp` 의 `is_valid_file_description()` 이 `INDEX`/`HEAP`/`SYSTEM`/`TEMP` 행만 읽어, 강제 머지 자동 확인이 요청한 "CMS 측 대응 여부 확인"을 다루는 이슈다.

## Issue Triage

**이슈 수행 목적**: CUBRID Manager(CMS를 통해 spacedb 결과를 받는 화면)가 OOS를 포함한 데이터베이스의 파일 용도별 공간을 정확히 보여 준다. 적어도 OOS 공간이 사라지거나 HEAP 값이 틀리게 보이지 않아야 한다.

**이슈 수행 이유**: OOS(Out-of-row Overflow Storage)는 11.5(guava)에 들어가는 기능으로, 큰 가변 길이 컬럼 값을 heap 레코드 밖의 OOS 파일에 저장한다. CBRD-27350 전에는 `cubrid spacedb` 가 OOS 파일을 HEAP에 합산했다(debug 빌드에서는 assert). CBRD-27350(엔진 develop `a2e7633c6e`, 2026-12-09)부터는 OOS를 별도 행으로 출력하고 HEAP에서 뺀다. CMS는 `spacedb` 결과 파일을 줄 단위로 읽으면서 `is_valid_file_description()` 으로 행을 거르는데, 이 함수가 `OOS` 행을 버린다(코드 확인).

**영향**: guava 엔진과 이 CMS로 OOS 컬럼이 있는 데이터베이스를 보면, dbspaceinfo의 HEAP 값이 OOS 파일 크기만큼 줄어 보이고 OOS 공간은 어디에도 나오지 않는다. 운영자는 테이블 데이터가 차지하는 공간을 실제보다 작게 보게 된다. OOS 컬럼이 없는 데이터베이스는 OOS 행이 0이므로 HEAP 값이 달라지지 않는다. CMS 응답을 쓰는 CUBRID Admin 화면(TOOLS-5013에서 `spacedb` 응답의 `fileinfo` 를 쓰는 것으로 확인됨)도 같은 영향을 받을 수 있으나 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 코드 근거

- CMS develop `6dbc069afd`(2026-12-14) `server/src/cm_cmd_exec.cpp:1035-1043`:

  ```cpp
  static bool is_valid_file_description (char *str)
  {
    if (strncmp (str, "INDEX", 5) != 0 && strncmp (str, "HEAP", 4) != 0 &&
        strncmp (str, "SYSTEM", 6) != 0 && strncmp (str, "TEMP", 4) != 0)
      {
        return false;
      }
    return true;
  }
  ```

- 같은 파일 `:1748-1765`: 이 검사를 통과한 행만 `fileSpaceDescriptions[]` 에 넣는다. 배열 크기는 `FILES_DESCRIPTION_NUM_LINES`(4, `server/src/cm_cmd_exec.h:43`)이고, 응답의 `fileinfo` 목록을 만드는 루프(`:1346`)도 4행을 전제로 한다. 따라서 검사에 `OOS` 만 추가하면 `OOS` 가 `HEAP` 다음 행이라 다섯 번째인 `TEMP` 행이 버려진다. 상수와 응답 형식도 함께 봐야 한다.
- 엔진 develop `0e61c6cdb8` `src/executables/util_cs.c:1003-1005`: `-p` 출력의 행 라벨은 `"INDEX", "HEAP", "OOS", "SYSTEM", "TEMP", "-"` 순서다. `SPACEDB_FILE_TYPE`(`src/storage/storage_common.h:594-603`)에 `SPACEDB_OOS_FILE` 이 HEAP 바로 뒤에 있다.

### 호환성 참고

엔진 PR #8963 본문에 따르면 spacedb의 client/server 응답에는 항목 수나 버전이 없어, client와 server는 같은 소스로 빌드되어야 한다. CMS는 `cubrid spacedb` 명령의 텍스트 출력을 읽으므로 이 프로토콜 제약과는 별개이지만, 같은 CMS가 OOS 행이 없는 이전 엔진(11.4 이하)과 새 엔진을 모두 지원해야 하는 점은 고려해야 한다.

### ANALYSIS에서 정할 것

- CMS 응답(`dbspaceinfo`)에 OOS를 별도 항목으로 추가할지, HEAP에 합산해 이전 의미를 유지할지
- 별도 항목으로 추가한다면 CUBRID Manager와 CUBRID Admin 클라이언트의 표시 변경이 필요한지
- OOS 행이 없는 이전 엔진의 출력과 함께 동작하는지

### 관련 이슈

- CBRD-27350: `cubrid spacedb` 에 OOS 카테고리 추가(엔진, PR #8963, 2026-12-09 머지)
- CBRD-26978: OOS 11.5 안정화 EPIC
- TOOLS-5013: CUBRID Admin이 CMS `spacedb` 응답을 쓰는 화면의 다른 결함(단위 문제, 해결됨). 이 이슈와 원인은 다르다.
