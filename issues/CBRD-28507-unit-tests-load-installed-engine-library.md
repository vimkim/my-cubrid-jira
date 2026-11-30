# [UNIT TEST] ctest가 빌드한 엔진 대신 설치본의 엔진 라이브러리와 유틸리티를 검증한다

**한 줄 요약**: CBRD-28468에서 OOS 단위 테스트 6개가 실패한 원인은 엔진 회귀가 아니었다. 테스트 바이너리가 빌드 트리의 라이브러리 대신 `$CUBRID/lib`에 설치된 예전 commit의 라이브러리를 로드한 것이 원인이었다. 이 이슈는 그 분석에서 드러난 단위 테스트 실행 구성의 빈틈 두 가지를 다룬다.

## Issue Triage

**이슈 수행 목적**: ctest로 단위 테스트를 실행하면, install 여부나 configure 뒤의 환경 변경과 관계없이 방금 빌드한 엔진 코드를 검증해야 한다.

**이슈 수행 이유**: 두 가지 빈틈이 확인되었다.
- 단위 테스트 바이너리는 빌드 트리의 라이브러리 경로를 `DT_RUNPATH`로 가진다. 동적 로더는 `DT_RUNPATH`보다 `LD_LIBRARY_PATH`를 먼저 찾는다. 그런데 CUBRID 환경 스크립트 `share/scripts/cubrid.sh`가 `LD_LIBRARY_PATH`에 `$CUBRID/lib`을 넣는다. 그래서 build만 하고 install하지 않은 상태에서 ctest를 실행하면, 마지막으로 설치한 commit의 `libcubrid.so`와 `libcubridsa.so`가 로드된다.
- DB를 만드는 fixture(`oos_setup_db` 등)는 configure할 때의 `PATH`와 `CUBRID`를 ctest 파일에 고정한다. 그래서 fixture는 설치본의 `cubrid` 유틸리티로 DB를 만들고, configure 뒤에 `$CUBRID`를 바꾸면 다른 설치본의 `cubrid`를 실행한다.

**영향**: 이 문제는 로컬에서 ctest로 엔진 변경을 확인하는 개발자에게 영향을 준다. 공식 CI(gha-ci)는 ctest 단위 테스트를 실행하지 않는다.
- **거짓 실패(확인됨)**: CBRD-28468이 실제 사례다. 구조체 배치를 바꾼 commit(`e638a2f224`, `cubthread::entry`에 `exec_token` 추가) 이후 테스트와 라이브러리의 필드 오프셋이 어긋나서, 테스트 6개가 매번 실패했다. 이 실패를 회귀로 오인해 bisect, 이슈 작성, 분석에 시간을 썼고, CBRD-28378(PR #8754)의 push 전 확인도 한동안 멈췄다.
- **거짓 통과(가능성)**: 같은 원리로, 테스트가 새 코드를 검증하지 않고 통과할 수 있다. CBRD-28468 분석에 따르면 그 환경에서 통과한 다른 OOS 단위 테스트도 설치된 예전 라이브러리를 검증한 것이었다. 거짓 통과가 실제로 결함을 놓친 사례는 아직 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

OOS 단위 테스트 바이너리에는 테스트 코드만 들어 있다. 검증 대상인 엔진 코드는 실행할 때 로드하는 `libcubrid.so`(SERVER_MODE)와 `libcubridsa.so`(SA_MODE)에 들어 있다. 그래서 테스트가 어느 라이브러리를 로드하는지가 곧 어떤 commit을 검증하는지를 정한다.

테스트가 엔진 구조체의 필드를 직접 읽으면, 필드 오프셋은 테스트를 컴파일할 때의 헤더 기준으로 테스트 바이너리에 고정된다. 라이브러리가 다른 commit이면 테스트가 어긋난 위치를 읽고 쓴다. 이 때문에 단정 실패뿐 아니라 SIGTRAP이나 SegFault도 생긴다. CBRD-28468의 분석 코멘트에 이 과정이 자세히 정리되어 있다.

### 빈틈 1: `LD_LIBRARY_PATH`가 빌드 트리의 라이브러리를 가린다

- 단위 테스트 바이너리의 `RUNPATH`는 빌드 트리를 가리킨다. 예를 들어 `test_oos_server`는 `<build>/cubrid:<build>/cubrid-cci/cci`를 가진다.
- `share/scripts/cubrid.sh`를 적용한 셸에서는 `LD_LIBRARY_PATH`에 `$CUBRID/lib`이 들어간다. 동적 로더는 이 경로를 `RUNPATH`보다 먼저 찾는다.
- 확인 방법은 다음과 같다. 결과가 `$CUBRID/lib`을 가리키면 설치본이 로드되는 것이다.

```bash
ldd "$BUILD_DIR/bin/test_oos_server" | grep libcubrid
ldd "$BUILD_DIR/bin/test_oos_bestspace" | grep libcubridsa
```

- 관찰: CBRD-28378 작업 환경(RHEL 9, release_gcc_unit preset)에서 셸 밖의 `ldd`는 빌드 트리의 `libcubridsa.so.11.5`를 가리켰다. 그런데 CUBRID 환경을 적용한 셸에서는 `$CUBRID/lib/libcubridsa.so.11.5`를 가리켰다. 같은 환경에서 build-and-install을 한 뒤 ctest를 실행하자 CBRD-28468의 6개 테스트가 모두 통과했다(전체 실행 3회).
- 관찰: 새 단위 테스트를 추가하고 build만 한 상태에서는, 엔진 수정이 테스트에 반영되지 않았다. install까지 해야 반영되었다.

### 빈틈 2: fixture가 configure 시점의 `PATH`와 `CUBRID`를 고정한다

- `unit_tests/oos/CMakeLists.txt`의 DB fixture는 `cmake -E env "CUBRID=$ENV{CUBRID}" ... "PATH=$ENV{PATH}"` 로 `scripts/setup_unittestdb.sh`를 실행한다. 이 스크립트가 `cubrid createdb`를 호출한다. `unit_tests/system_catalog/CMakeLists.txt`도 같은 방식을 쓴다.
- `$ENV{...}`는 configure할 때 값이 결정되어 `CTestTestfile.cmake`에 그대로 기록된다. 그래서 fixture는 빌드한 commit이 아니라 설치본의 `cubrid`로 DB를 만든다. configure 뒤에 `$CUBRID`를 바꾸면 그 설치본조차 아닌, configure 당시의 설치본을 실행한다.
- 관찰(CBRD-28468 분석, Hyung-Gyu Ryoo): 이 경우 실행된 `cubrid`가 "Symbol `prm_Def' has different size in shared object" 경고를 낸 뒤 `sysprm_check_id_order ()`의 assert로 종료되었다.

### 부가 관찰: ctest가 남긴 `cub_master`가 install을 막는다

server fixture를 쓰는 테스트가 끝난 뒤에도, 테스트가 띄운 `cub_master`가 남는 경우가 있었다. 이 프로세스가 설치본을 사용 중이면 다음 install이 거부된다. 그러면 설치본의 라이브러리가 예전 commit에 머물러 빈틈 1이 계속 이어진다. 일반 셸에서 실행한 `cubrid master stop`으로 멈추지 않아 프로세스를 직접 종료한 경우도 있었다. ctest가 별도 소켓 디렉터리(`CUBRID_TMP`)로 `cub_master`를 띄웠기 때문으로 추정한다. 이 현상이 테스트 정리 단계의 누락인지, 실행 환경 설정의 문제인지는 확인하지 않았다.

### Expected Result

- build만 하고 ctest를 실행해도, 테스트가 방금 빌드한 엔진 라이브러리를 로드한다. 또는 설치본과 빌드가 다르면 테스트가 실행 전에 명확한 오류로 멈춘다.
- DB fixture가 사용하는 `cubrid` 유틸리티와 테스트가 로드하는 라이브러리가 같은 commit이다.

### Actual Result

- 테스트는 `LD_LIBRARY_PATH`의 설치본 라이브러리를 로드한다. 설치본이 다른 commit이면 경고 없이 다른 코드를 검증한다.
- fixture는 configure 시점의 `PATH`와 `CUBRID`에 있는 설치본 `cubrid`로 DB를 만든다.

### ANALYSIS 확인 사항

- 단위 테스트가 빌드 트리의 라이브러리를 로드하도록 고정하는 방법은 무엇인가? ctest 환경에서 `LD_LIBRARY_PATH`를 정리하는 방법, 빌드 트리 라이브러리를 `LD_LIBRARY_PATH` 앞에 두는 방법, 실행 전에 commit 일치를 확인하는 방법 등을 비교한다.
- fixture가 빌드 트리의 유틸리티를 쓰게 할 수 있는가? 아니면 install을 ctest의 전제 조건으로 명시해야 하는가?
- OOS 외 단위 테스트(`unit_tests/system_catalog` 등)도 같은 영향을 받는가?
- 테스트가 띄운 `cub_master`가 남는 조건은 무엇이고, fixture cleanup이 이를 정리해야 하는가?

### Additional Information

- 관련 이슈: CBRD-28468 (이 문제로 생긴 거짓 회귀, Not a bug로 Resolved)
- 관련 분석: CBRD-28468의 Hyung-Gyu Ryoo 분석 코멘트에 원인, 검증 표, 수정 방향 권고가 있다.
