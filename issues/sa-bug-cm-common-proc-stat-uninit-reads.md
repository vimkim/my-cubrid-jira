# [Bug][cm_common] cm_get_proc_stat()과 cm_get_host_stat()이 /proc 읽기 실패·누락 시 미초기화 변수로 통계를 계산한다

**한 줄 요약**: fscanf() 반환값 미확인 및 /proc/meminfo 내 Buffers/Cached 누락 가능성으로 미초기화 vmem_pages/rmem_pages/buffers/cached가 계산에 합산되는 결함이다.

## Issue Triage

**이슈 수행 목적**: 관련 지역 변수들을 0으로 초기화하고 fscanf() 성공 개수를 검사하도록 보완한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.UndefinedBinaryOperatorResult)가 828, 930행을 검출했고 소스를 확인했다.

**영향**: 대상 프로세스 종료 직후 statm 읽기 실패나 컨테이너/가상 procfs 환경에서 메모리 통계가 쓰레기 값으로 오염된다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`cm_get_proc_stat()` 799~800행의 `vmem_pages`, `rmem_pages`가 미초기화 상태에서 827행 `fscanf(memfp, "%lu%lu", ...)` 반환값을 확인하지 않아 읽기 실패 시 828~829행이 쓰레기 값을 곱한다. `cm_get_host_stat()` 843~844행의 `buffers`, `cached`도 미초기화이고 `n_memitem` 카운트에서 빠져 있어 `/proc/meminfo`에 `Buffers:`나 `Cached:`가 없으면 930행 `stat->mem_physical_free += (buffers + cached);`가 미초기화 값을 더한다.

- **대상 함수**: `cm_get_proc_stat(), cm_get_host_stat()`
- **소스 위치**: `src/cm_common/cm_mem_cpu_stat.c:828, 930` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.UndefinedBinaryOperatorResult`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

대상 프로세스가 `fopen`~`fscanf` 사이 종료되거나 `/proc/meminfo`에 `Buffers`/`Cached` 항목이 없는 환경에서 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`
