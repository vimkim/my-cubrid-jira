# [BUILD] 빌드 성능 개선: 3rdparty 빌드가 엔진 컴파일을 막지 않게 하고 3rdparty의 불필요한 빌드 작업을 줄인다

**한 줄 요약**: Linux Ninja 빌드에서 엔진 오브젝트 컴파일이 8개 3rdparty 라이브러리 빌드가 모두 끝날 때까지 시작하지 못하고, 3rdparty 빌드는 CUBRID가 쓰지 않는 산출물까지 순차적으로 만든다. 이 두 낭비를 없앤 PoC는 같은 커밋의 클린 빌드 시간을 ccache가 데워진 경우 41~44%, ccache가 없는 경우 10~31% 줄였다.

## PoC 결과 요약

같은 커밋(`develop` `6ec6ac955c`)의 Debug 클린 빌드를 변경 전후로 번갈아 측정했다. `MAKEFLAGS`는 지웠고, 3rdparty 버전과 최적화 수준은 바꾸지 않았다.

| 조건 | 변경 전 (초) | PoC (초) | 단축 |
|---|---|---|---|
| 개발 서버 80코어, ccache 적중 98% 이상 (2회) | 44.8, 45.5 | 25.2, 25.5 | **44% (45.2초 → 25.4초)** |
| CPU 8개(`taskset`)·`ninja -j10`, ccache 적중 (1회) | 49.0 | 29.1 | **41%** |
| 개발 서버 80코어, ccache 없음 (3회) | 150.0, 151.1, 150.3 | 101.4, 103.1, 105.4 | **31% (150.5초 → 103.3초)** |
| CPU 8개(`taskset`)·`ninja -j10`, ccache 없음 (1회) | 396.9 | 356.8 | **10%** |

- ccache가 적중하는 빌드는 엔진 컴파일이 몇 초면 끝나므로 3rdparty 빌드가 임계 경로다. 이 경우 3rdparty 레시피 축소가 효과의 대부분이다. 마지막 3rdparty 단계가 끝나는 시점이 37.2초에서 18.6초로 당겨졌다.
- ccache가 없는 빌드는 3rdparty를 기다리며 놀던 CPU를 엔진 컴파일이 채운다. 마지막 3rdparty 단계가 끝나기 전에 시작한 엔진 오브젝트가 4개에서 1,064개(80코어), 231개(CPU 8개)로 늘었다. CPU 8개에서는 전체 CPU 작업량이 상한이라 단축 폭이 작다.
- CPU 8개 조건은 개발 서버에서 `taskset`으로 흉내 낸 것이다. 같은 서버에서 다른 사용자의 빌드가 함께 돌았다(load average 30~100). GHA CI 러너에서의 효과는 ANALYSIS에서 측정한다.
- 변경 후 빌드에서 3rdparty 헤더를 include한 엔진 오브젝트 982개 모두가 해당 라이브러리의 헤더 준비 단계에 order-only 의존을 가진다. `build.ninja`의 의존 그래프와 `ninja -t deps`를 비교하는 검사로 확인했다.

## Issue Triage

**이슈 수행 목적**: Linux Ninja 빌드에서 엔진 컴파일이 필요한 3rdparty 헤더가 준비되는 즉시 시작하고, 3rdparty는 CUBRID가 사용하는 산출물만 병렬로 빌드하도록 하여 개발자 빌드와 CI 빌드의 대기 시간을 줄인다.

**이슈 수행 이유**: 엔진 target이 3rdparty 전체(`EP_TARGETS`)에 의존하므로, 엔진 오브젝트 1,547개 중 4개만 마지막 3rdparty가 끝나기 전에 시작한다. 그 구간에는 CPU 대부분이 논다. 3rdparty 쪽에서는 unixODBC의 도구와 드라이버, re2의 공유 라이브러리, OpenSSL의 `openssl` 명령, expat와 libedit의 예제처럼 CUBRID가 쓰지 않는 산출물을 만들고, 대부분의 `make`가 `-j` 없이 순차로 돈다. 장벽 제거와 레시피 축소를 함께 적용한 PoC는 80코어 개발 서버의 클린 빌드를 ccache가 적중할 때 44%, ccache가 없을 때 31% 줄였다.

**영향**: 엔진 코드를 고칠 때마다 빌드를 기다리는 개발자와, PR마다 debug와 release 빌드를 수행하는 GHA CI가 영향을 받는다. 새 worktree나 빌드 디렉터리를 만들 때마다 3rdparty를 처음부터 다시 빌드하므로, ccache가 데워진 경우에도 빌드 시간의 대부분(32.6초 중 26.8초)이 3rdparty다. CI(CPU 8개)에서는 3rdparty 구간이 ninja 전체 250.8초 중 37.6초, ccache가 없으면 335.0초 중 93.9초였다(CBRD-27712의 측정). CPU 8개로 제한한 같은 서버의 PoC 측정에서는 ccache가 적중할 때 41%, ccache가 없을 때 10%가 줄었다. GHA CI 러너에서의 효과는 아직 측정하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. Linux Ninja 빌드만 대상으로 한 PoC(`3rdparty/CMakeLists.txt`, `broker/CMakeLists.txt` 변경)로 아래 결과를 확인했다.

---

## AI-Generated Context

## Description

### 무엇이 문제인가

CUBRID의 Linux 빌드는 `3rdparty/CMakeLists.txt`에서 8개 라이브러리(OpenSSL, unixODBC, expat, libedit, re2, lz4, rapidjson, oneTBB)를 `ExternalProject`로 빌드한 뒤 엔진을 빌드한다. 문제는 두 가지다.

1. **엔진 컴파일 장벽.** `cubrid`, `cubridsa`, `cubridcs`, `cascci`, `csql`, `cub_admin`이 `add_dependencies(... ${EP_TARGETS})` 로 3rdparty 전체에 의존한다. Ninja 생성기는 이 의존을 각 오브젝트의 order-only 의존으로 옮기므로, 오브젝트 하나도 가장 늦게 끝나는 3rdparty(로컬에서는 OpenSSL 또는 unixODBC)를 기다린다. 3rdparty끼리는 서로 의존하지 않고 이미 동시에 시작한다. 장벽은 3rdparty와 엔진 사이에만 있다.
2. **불필요하고 순차적인 3rdparty 빌드 작업.**
   - unixODBC는 configure 옵션 없이 전체(드라이버 관리자, `isql`·`odbcinst` 등 도구, `libodbccr`, `libodbcinst`)를 빌드한다. CUBRID는 `cas_cgw`에서 `libodbc.so`와 헤더만 쓰고, 설치본에는 `libodbc.so`를 넣지 않는다(CBRD-27711).
   - re2는 `make` 기본 target으로 정적 라이브러리와 공유 라이브러리를 둘 다 빌드한다. CUBRID는 `libre2.a`만 쓴다.
   - OpenSSL은 `build_sw`와 `install_sw`로 `openssl` 명령과 `c_rehash`까지 만든다.
   - expat는 예제와 테스트 라이브러리를, libedit는 예제를 함께 빌드한다.
   - rapidjson은 헤더만 쓰는데 CMake configure와 빌드를 수행한다.
   - expat, libedit, unixODBC, re2, lz4의 `BUILD_COMMAND`는 `-j` 없는 `make`다. CMake는 Ninja의 `-j`를 ExternalProject의 `make`에 넘기지 않으므로, 환경 변수 `MAKEFLAGS`가 없는 CI에서는 이들이 순차로 빌드된다.

### PoC 변경 내용

- 엔진 target은 3rdparty 전체 대신 라이브러리별 헤더 준비 단계에 의존한다. re2, lz4, rapidjson, oneTBB는 압축을 푼 소스의 헤더를 읽으므로 download 단계다. expat, libedit, OpenSSL은 공개 헤더만 `3rdparty/include`로 복사하는 headers 단계를 둔다. OpenSSL은 configure 직후 `make build_generated`로 생성 헤더를 만든 뒤 복사한다. 소스 디렉터리를 include 경로로 노출하면 libedit의 내부 헤더 `search.h`가 시스템 `<search.h>`를 가리는 것을 확인했기 때문이다.
- 링크는 각 라이브러리의 build 단계가 만들고 `BUILD_BYPRODUCTS`로 선언한 아카이브를 파일 단위로 기다린다. install 단계는 unixODBC의 `libodbc.so`와 헤더를 제외하고 없앴다.
- unixODBC 전체에는 gateway target(`cas_cgw_lib`, `cub_cas_cgw`)만 의존한다.
- 3rdparty 레시피에서 CUBRID가 쓰지 않는 산출물을 빼고 `make -j`로 빌드한다(아래 라이브러리별 표의 후보).
- oneTBB include 경로에 빠져 있던 `Source/libtbb/include`를 더했다. 지금까지는 oneTBB install 단계가 `3rdparty/include/oneapi`를 채워 이 누락이 드러나지 않았다.
- 3rdparty 번들 빌드는 Ninja 생성기를 요구한다.

### 초기 분석 측정

환경: 80코어 개발 서버, Rocky Linux 9, GCC 11.5, CMake 3.26.5, Ninja 1.10.2, `develop` `dd84074ab8`, Debug 빌드(`CMakePresets.json`의 GCC debug 구성). 다른 사용자의 빌드가 같은 서버를 쓰고 있어(load average 20~150) cold 빌드는 변경 전후를 번갈아 각 4회 수행했다.

장벽 제거 프로토타입은 생성된 `build.ninja`에서 엔진 target의 3rdparty order-only 의존을 지우고, 각 오브젝트에 그 오브젝트가 실제로 include하는 3rdparty에 대한 order-only 의존만 붙였다. include 여부는 이전 빌드의 `ninja -t deps`로 확인했다. 링크 단계는 원래대로 3rdparty 라이브러리 파일을 입력으로 기다린다.

| 조건 | 현재 | 장벽 제거 프로토타입 | 3rdparty를 미리 빌드한 경우 |
|---|---|---|---|
| ccache 미적중 (초, 회차별) | 149.5, 133.9, 141.6, 124.4 (평균 137.4) | 96.3, 118.0, 98.5, 99.4 (평균 103.1) | 측정 잡음이 커서 제외 |
| ccache 적중률 98.9% (초, 회차별) | 32.4, 32.8 | 28.7, 29.5 | 14.0, 13.7 |

- ccache 미적중 빌드에서 처음 48초 동안 실행 중인 ninja 작업은 82개 중 평균 15개 정도였다. 장벽을 없애자 이 구간이 82개 이상으로 찼다.
- ccache가 데워진 빌드에서는 엔진 컴파일이 몇 초면 끝나므로 3rdparty 자체가 임계 경로다. 장벽만 없애서는 3.5초만 줄고, 3rdparty 빌드 시간을 줄여야 효과가 난다.
- 장벽을 없애면 3rdparty가 엔진 컴파일과 CPU를 나눠 쓰므로 OpenSSL과 unixODBC가 늦게 끝나 빌드 끝부분의 임계 경로가 된다. 프로토타입에서 unixODBC configure가 32초에서 82~102초로 늘어났다. 3rdparty 레시피 축소가 장벽 제거와 함께 필요한 이유다.

엔진 오브젝트 1,545개가 include하는 3rdparty 헤더(`ninja -t deps` 기준):

| 분류 | 오브젝트 수 |
|---|---|
| 3rdparty 헤더를 쓰지 않음 | 563 |
| re2, lz4, rapidjson, oneTBB 헤더만 씀. 이 헤더는 압축을 푼 소스 디렉터리에서 읽으므로 압축 해제 직후 준비된다 | 942 |
| OpenSSL(15), unixODBC(5), expat(3), libedit(1) 헤더를 씀. 현재는 설치 단계가 끝나야 준비된다 | 40 |

OpenSSL 헤더를 쓰는 15개 중 9개는 `cascci`이다. `cubrid`, `cubridsa`, `cubridcs`가 `cascci`를 PUBLIC으로 링크하므로, Ninja에서 이들의 오브젝트는 `cascci`의 order-only 의존까지 기다린다. 따라서 장벽을 없애도 OpenSSL 헤더 준비 시점은 남는다.

3rdparty 라이브러리별 단독 빌드 시간(초, 2회). `MAKEFLAGS`를 지우고 ccache를 끈 채 CI와 같은 `-j16` 상한으로 한 라이브러리씩 빌드했다. 후보는 결과 라이브러리가 같은 범위에서 불필요한 산출물만 뺐다.

| 라이브러리 | 현재 | 후보 | 후보의 변경 |
|---|---|---|---|
| re2 | 49.6, 47.7 | 2.8, 2.6 | `obj/libre2.a`만 빌드, `make -j` |
| unixODBC | 60.3, 59.2 | 20.0, 20.1 | 드라이버 관리자와 그 의존 디렉터리만 빌드, `make -j` |
| OpenSSL | 30.3, 30.2 | 25.6, 25.4 | `no-apps`, `build_libs`, `install_dev` |
| expat | 15.3, 15.3 | 7.4, 7.5 | `--without-examples --without-tests`, `make -j` |
| libedit | 13.2, 13.2 | 7.7, 7.4 | `--disable-examples`, `make -j` |
| lz4 | 7.9, 7.6 | 7.9, 7.6 | `make -j`로는 줄지 않음. lz4 `Makefile`이 다섯 소스를 한 번의 컴파일러 호출로 빌드한다 |
| oneTBB | 5.1, 5.2 | 4.7, 4.7 | Ninja 생성기 |
| rapidjson | 0.3 | 0 | configure와 빌드 생략 |

CI 조건의 단계별 시간은 CBRD-27712에 남은 측정(2026-11-02, CPU 8개, release)과 같다. ccache가 없으면 re2 빌드 67.6초, expat 빌드 30.2초, libedit 빌드 20.5초, unixODBC 빌드 45.3초였다. 이 값은 위의 순차 `make`와 일치한다.

### 기존 이슈와의 관계

- CBRD-27712(3rdparty 분리 빌드 및 경로 지정 재사용, Won't Do): 빌드한 3rdparty prefix를 CI 이미지에 보관해 재사용하는 안은 CI 이미지 재생성과 fingerprint 운영 비용 때문에 진행하지 않기로 했다. 이 이슈는 prefix 재사용을 다시 제안하지 않는다. 빌드 그래프의 장벽과 3rdparty 빌드 레시피 자체를 줄이므로 CI 이미지 운영 절차가 바뀌지 않는다.
- CBRD-27711(빌드한 unixODBC가 설치된 Gateway에서 사용되지 않음): unixODBC의 공급원과 버전 정책을 다룬다. 이 이슈는 그 정책을 바꾸지 않고, 현재 정책에서 CUBRID가 쓰는 `libodbc.so`와 헤더만 빌드한다. 엔진 target이 unixODBC를 기다리지 않게 하는 변경은 CBRD-27711의 검토 의견(`libodbc` 의존을 `cas_cgw_lib`에만 건다)과 같다.

### 범위

- Linux Ninja 빌드만 대상으로 한다. 작성자 확인에 따르면 Windows 빌드는 더 이상 지원하지 않으며, Unix Makefiles 생성기(`build.sh -g make`)는 이 변경의 검증 대상에서 뺀다. 두 경로의 지원 여부와 빌드 스크립트·문서 반영은 ANALYSIS에서 확인한다.
- 3rdparty의 최적화 수준(CBRD-27218), 링크 형태(정적 라이브러리, `libodbc.so`), 버전은 바꾸지 않는다.

## Acceptance Criteria

- 엔진 오브젝트 컴파일이 3rdparty 전체가 아니라 그 오브젝트가 쓰는 3rdparty 헤더의 준비만 기다린다.
- 3rdparty 빌드가 CUBRID가 링크하거나 include하지 않는 산출물을 만들지 않고, `MAKEFLAGS` 같은 환경 변수 없이도 병렬로 빌드된다.
- 같은 소스에서 변경 전후 빌드한 엔진 바이너리가 같은 3rdparty 라이브러리를 링크하고, 클린 빌드가 반복 수행에서 헤더 누락 없이 성공한다.
- 개발 서버의 cold 빌드와 ccache가 데워진 빌드, CI(CPU 8개)의 빌드 시간을 변경 전후로 같은 조건에서 측정해 남긴다.

## Open Questions for ANALYSIS

- 새 소스가 3rdparty 헤더를 include할 때 의존 선언이 누락되면, 증분 빌드는 통과하고 클린 빌드에서만 간헐적으로 실패할 수 있다. 이를 CI에서 검출하는 방법(예: 빌드 후 `ninja -t deps`와 선언된 의존 비교)이 필요한가.
- OpenSSL 헤더를 쓰는 오브젝트가 OpenSSL 설치 전에 생성 헤더를 읽도록 하는 방식(configure 직후 `make build_generated`)이 OpenSSL 버전 변경에도 유지되는가.
- CI에서 3rdparty와 엔진 컴파일이 CPU 8개를 나눠 쓸 때 임계 경로가 어떻게 바뀌는가.
