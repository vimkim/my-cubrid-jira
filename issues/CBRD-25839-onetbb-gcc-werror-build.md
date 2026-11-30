# [BUILD] GCC 13 이상에서 번들 oneTBB 정적 빌드가 -Werror=stringop-overflow로 실패

**한 줄 요약**: CUBRID가 함께 빌드하는 oneTBB v2021.11.0은 경고를 오류로 처리하는 `TBB_STRICT` 기본값으로 빌드되어, GCC 13 이상에서 컴파일러의 오탐 경고 하나 때문에 TBB 빌드가 실패하고 CUBRID 빌드도 이어서 멈춘다.

## Issue Triage

**이슈 수행 목적**: CUBRID가 지원한다고 밝힌 GCC 8.3 이상 범위의 최신 GCC로도 번들 oneTBB와 CUBRID를 빌드할 수 있게 한다.

**이슈 수행 이유**: develop `26c69b7c69`이 받는 oneTBB v2021.11.0을 CUBRID와 같은 CMake 옵션으로 빌드하면 GCC 13.3, 14.2, 15.2, 16.2에서 모두 `-Werror=stringop-overflow` 오류로 실패한다. 같은 오류가 upstream에 GCC 12~14의 정적 Release 빌드 문제로 등록되어 있고, 아직 열려 있다.

**영향**: Ubuntu 24.04 이후, Fedora 같은 최신 배포판의 기본 GCC로 CUBRID를 빌드하는 개발자와 외부 기여자는 3rdparty 단계에서 빌드가 멈춘다. CircleCI와 Jenkins 빌드 설정은 devtoolset-8(GCC 8)을 지정하고, Rocky Linux 9의 기본 GCC는 11이어서 이 실패가 드러나지 않는다. 지금은 `3rdparty/CMakeLists.txt`를 직접 고쳐 `-DTBB_STRICT=OFF`를 넣는 식으로만 우회할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

CUBRID는 Intel oneTBB를 소스에서 정적 라이브러리로 빌드해 `libcubrid.so`에 링크한다. 서버의 연결 처리 모듈(`src/connection/`)과 메모리 모니터(`src/base/memory_monitor_sr.cpp`)가 TBB의 동시성 컨테이너를 사용한다. 버전은 [`3rdparty/CMakeLists.txt:28`](https://github.com/CUBRID/cubrid/blob/26c69b7c6962fc56f69a7273a6b2fb225e1a030e/3rdparty/CMakeLists.txt#L28)의 v2021.11.0이고, 빌드 옵션은 [`3rdparty/CMakeLists.txt:558`](https://github.com/CUBRID/cubrid/blob/26c69b7c6962fc56f69a7273a6b2fb225e1a030e/3rdparty/CMakeLists.txt#L558)의 `LIBTBB_CONFIGURE`이다. 이 옵션은 `-DBUILD_SHARED_LIBS=OFF -DCMAKE_BUILD_TYPE=Release`를 지정하고 `TBB_STRICT`는 지정하지 않는다.

oneTBB의 `TBB_STRICT` 옵션은 기본값이 `ON`이며, 켜져 있으면 GCC와 Clang에 `-Werror`를 붙인다. 따라서 TBB 소스에서 경고가 하나라도 나오면 TBB 빌드가 실패한다.

GCC 13 이상은 TBB의 `concurrent_monitor.h:430`에서 `std::atomic<bool>::store()`가 인라인되는 경로에 `-Wstringop-overflow` 경고를 낸다. 크기가 0인 영역에 1바이트를 쓴다는 경고인데, upstream에서는 오탐으로 보고 GCC 버전별로 경고를 끄는 방식으로 대응하고 있다. 이 경고가 `-Werror`로 오류가 되어 `concurrent_bounded_queue.cpp`, `address_waiter.cpp`, `arena.cpp`, `threading_control.cpp`의 컴파일이 멈춘다.

CUBRID의 [README](https://github.com/CUBRID/cubrid/blob/26c69b7c6962fc56f69a7273a6b2fb225e1a030e/README.md#build-requirements)는 빌드 요구 사항을 "GCC 8.3 or newer"로 안내한다. 이번에 확인한 GCC 13~16은 이 범위에 들어가지만 빌드에 실패한다.

이 이슈는 처음에 Clang 빌드 실패로 등록되었다. 다시 확인한 결과 oneTBB는 Clang 18~23에서 모두 빌드되었고, 실패는 GCC에서만 재현되었다. 한편 Clang 19 이상에서는 번들 rapidjson v1.1.0도 빌드를 막았는데, 이는 [CBRD-27091](https://jira.cubrid.org/browse/CBRD-27091)에서 rapidjson을 올리면서 해결되었다. 아래 Additional Information에 정리했다.

## Test Build

- 기준 소스: [develop `26c69b7c69`](https://github.com/CUBRID/cubrid/commit/26c69b7c6962fc56f69a7273a6b2fb225e1a030e)
- oneTBB 소스: `https://github.com/CUBRID/3rdparty/raw/develop/tbb/v2021.11.0.tar.gz` (SHA256 `782ce0ca...ac363`, CUBRID가 지정한 해시와 일치)
- 확인 일자: 2026-12-01

| OS | 컴파일러 | CMake | 결과 |
|---|---|---|---|
| Rocky Linux 9.6 | GCC 11.5.0 | 3.26.5 | 성공 |
| Ubuntu 24.04 | GCC 13.3.0 | 3.28.3 | 실패 |
| Ubuntu 24.04 | GCC 14.2.0 | 3.28.3 | 실패 |
| Ubuntu 26.04 | GCC 15.2.0 | 4.2.3 | 실패 (*) |
| Fedora 45 | GCC 16.2.1 | 4.3.0 | 실패 (*) |
| Ubuntu 24.04 / 25.10 / 26.04, Rocky Linux 9.6, Fedora 45 | Clang 18.1, 19.1, 20.1, 21.1, 23.1 | 3.x / 4.x | 성공 (*) |

(*) CMake 4 환경은 아래 Additional Information의 configure 오류를 피하려고 `-DCMAKE_POLICY_VERSION_MINIMUM=3.5`를 추가해 컴파일 단계까지 확인했다.

GCC 12는 시험하지 않았다. upstream 보고에 따르면 GCC 12에서도 같은 오류가 난다.

## Repro

아래 명령은 CUBRID가 쓰는 TBB 소스와 옵션을 그대로 사용해 TBB만 빌드한다. Ubuntu 24.04 컨테이너에서 실행했다.

```sh
podman run --rm -it docker.io/library/ubuntu:24.04 bash
apt-get update && apt-get install -y cmake make g++ curl ca-certificates
curl -sSL -o tbb.tar.gz https://github.com/CUBRID/3rdparty/raw/develop/tbb/v2021.11.0.tar.gz
tar xzf tbb.tar.gz && cd oneTBB-2021.11.0
cmake -DCMAKE_INSTALL_PREFIX=/tmp/inst -DCMAKE_INSTALL_LIBDIR=lib \
  -DCMAKE_CXX_FLAGS=-DTBB_ALLOCATOR_TRAITS_BROKEN -D__TBB_DYNAMIC_LOAD_ENABLED=0 \
  -DTBBMALLOC_BUILD=OFF -DTBBMALLOC_PROXY_BUILD=OFF -DTBB_TEST=OFF -DTBB_ENABLE_IPO=OFF \
  -DBUILD_SHARED_LIBS=OFF -DCMAKE_BUILD_TYPE=Release .
make -j8
```

CUBRID 빌드 경로로도 확인했다. 같은 Ubuntu 24.04 컨테이너에 CUBRID 빌드 의존성을 설치하고, 기준 커밋에서 TBB 외부 프로젝트만 빌드했다.

```sh
apt-get install -y cmake make g++ git flex bison default-jdk libncurses-dev \
  systemtap-sdt-dev perl autoconf automake libtool pkg-config
git submodule update --init cubrid-cci
cmake -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo
cmake --build build --target libtbb
```

## Actual Result

```text
In member function 'void std::__atomic_base<_IntTp>::store(__int_type, std::memory_order) [with _ITp = bool]',
    inlined from 'void std::atomic<bool>::store(bool, std::memory_order)' at /usr/include/c++/13/atomic:104:20,
    inlined from 'void tbb::detail::r1::concurrent_monitor_base<Context>::abort_all_relaxed() [with Context = long unsigned int]' at src/tbb/concurrent_monitor.h:430:53,
    ...
    inlined from 'void tbb::detail::r1::deallocate_bounded_queue_rep(uint8_t*, std::size_t)' at src/tbb/concurrent_bounded_queue.cpp:45:40:
/usr/include/c++/13/bits/atomic_base.h:481:25: error: 'void __atomic_store_1(volatile void*, unsigned char, int)' writing 1 byte into a region of size 0 overflows the destination [-Werror=stringop-overflow=]
make[2]: *** [src/tbb/CMakeFiles/tbb.dir/build.make:132: src/tbb/CMakeFiles/tbb.dir/concurrent_bounded_queue.cpp.o] Error 1
```

GCC 14~16에서도 같은 위치에서 같은 오류가 난다.

CUBRID 빌드 경로에서는 GCC 13.3.0으로 configure까지 성공한 뒤 `libtbb` 외부 프로젝트의 빌드 단계에서 멈춘다.

```text
CMake Error at build/3rdparty/Stamp/libtbb/libtbb-build-RelWithDebInfo.cmake:49 (message):
  Command failed: 2
   'make' '-j16'
make: *** [Makefile:359: libtbb] Error 2
```

비교를 위해 2025-10-02 develop([`37e97e6464`](https://github.com/CUBRID/cubrid/commit/37e97e64640a0fb5f7510cac7b6fc7208ed5cd84))을 같은 방법으로 Clang 20.1.8로 빌드하면 `libtbb.a`가 생성된다.

## Expected Result

README가 지원한다고 밝힌 GCC 버전 범위에서 번들 oneTBB를 빌드할 수 있고, 이어서 CUBRID 빌드가 진행된다.

## Additional Information

### upstream 기록

- [oneTBB #1627](https://github.com/uxlfoundation/oneTBB/issues/1627) (열림): 같은 `-Werror=stringop-overflow` 오류이다. 메인테이너가 GCC 12~14에서 정적 Release 빌드(`-DBUILD_SHARED_LIBS=OFF -DCMAKE_BUILD_TYPE=Release`)로 재현된다고 확인했다. CUBRID의 빌드 조건과 같다.
- [oneTBB #1466](https://github.com/uxlfoundation/oneTBB/issues/1466), [#1508](https://github.com/uxlfoundation/oneTBB/issues/1508) (닫힘): 같은 계열의 GCC 12 보고이다.
- [oneTBB PR #2029](https://github.com/uxlfoundation/oneTBB/pull/2029) (2026-03 병합): GCC 12~14용 경고 우회를 GCC 15까지 넓혔다. 이 변경이 어느 oneTBB 릴리스부터 들어갔는지, GCC 16도 다루는지는 확인하지 않았다.

### 같은 시기 Clang 빌드를 막던 rapidjson

rapidjson v1.1.0의 `document.h`는 Clang 19 이상과 GCC 14 이상에서 `GenericStringRef`의 const 멤버 대입 때문에 컴파일되지 않았다. `cannot assign to non-static data member 'length' with const-qualified type` 오류이다. [CBRD-27091](https://jira.cubrid.org/browse/CBRD-27091)([PR #7905](https://github.com/CUBRID/cubrid/pull/7905))에서 rapidjson을 v1.1.0-250205로 올린 뒤에는 이 오류가 나지 않는다. 이 이슈의 범위에는 포함하지 않는다.

### CMake 4에서의 oneTBB configure 실패 (별도 문제)

oneTBB v2021.11.0의 `CMakeLists.txt`는 `cmake_minimum_required(VERSION 3.1)`을 선언한다. CMake 4는 3.5 미만 호환을 제거했으므로, CMake 4가 기본인 Ubuntu 26.04와 Fedora 45에서는 컴파일 전에 configure 단계에서 실패한다.

```text
CMake Error at CMakeLists.txt:15 (cmake_minimum_required):
  Compatibility with CMake < 3.5 has been removed from CMake.
```

원인과 대응이 이 이슈와 다르므로 별도 이슈로 다루는 것을 제안한다. oneTBB 업그레이드를 해결 방안으로 고른다면 두 문제를 함께 해결할 수 있는지 ANALYSIS에서 확인한다.

## Options for Analysis

아래는 ANALYSIS에서 검토할 후보이며, 확정된 방안이 아니다.

| 후보 방안 | 기대 효과와 장점 | 한계·단점과 실패 조건 | 비용·위험·호환성 | 근거와 ANALYSIS 확인 사항 |
|---|---|---|---|---|
| `LIBTBB_CONFIGURE`에 `-DTBB_STRICT=OFF` 추가 | 옵션 한 줄로 모든 컴파일러 버전의 경고성 실패를 막는다. 보고자가 2024-12부터 개인 빌드에서 써 온 우회와 같다. | TBB의 모든 경고가 오류로 처리되지 않으므로, 진짜 문제를 알려 주는 새 경고도 놓칠 수 있다. | 생성 코드는 바뀌지 않는다. 다른 3rdparty도 이미 `-w`로 경고를 끈다. | 경고를 끄는 정책이 다른 3rdparty와 일관적인지 확인한다. |
| `-Wno-error=stringop-overflow`만 추가 | 문제가 된 경고만 오류에서 빼고, 나머지 `-Werror`는 유지한다. | 다음 GCC 버전에서 다른 경고가 새로 생기면 다시 실패한다. Clang에는 없는 옵션이라 컴파일러별로 넣어야 한다. | 변경 범위가 가장 좁다. | GCC 16 이후에 다른 경고가 나는지 확인한다. |
| oneTBB를 PR #2029 이후 릴리스로 업그레이드 | upstream의 우회를 그대로 받는다. CMake 4 configure 실패도 함께 해결될 수 있다. | 그 릴리스가 GCC 16까지 다루는지 모른다. `TBB_STRICT`가 켜져 있는 한 다음 GCC에서 같은 일이 반복될 수 있다. | TBB API와 동작 변경이 TBB를 쓰는 연결 처리 모듈과 메모리 모니터에 미치는 영향을 검증해야 한다. 3rdparty 저장소에 새 tarball도 올려야 한다. | 대상 릴리스, 변경 내역, 회귀 테스트 범위를 정한다. |

첫 번째 후보는 가장 단순하지만 경고 검출을 포기한다. 두 번째 후보는 검출을 유지하는 대신 GCC 버전이 오를 때마다 관리가 필요하다. 세 번째 후보는 근본적이지만 비용이 크고, 단독으로는 다음 GCC 버전에 대한 보장이 없다. 업그레이드 시점과 상관없이 첫 번째 또는 두 번째 후보를 먼저 적용할 수도 있다. 선택은 ANALYSIS에서 결정한다.
