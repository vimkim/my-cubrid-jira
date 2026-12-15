# [Bug][broker] cas_runner의 main()이 pthread_create() 반환값을 < 0으로 검사해 실패를 놓치고 미초기화 thr_id에 pthread_join()을 호출한다

**한 줄 요약**: 양수 errno를 반환하는 pthread_create()/pthread_join()의 반환값을 < 0으로 검사해 스레드 생성 실패 시 미초기화 pthread_t를 join하며 크래시할 수 있는 결함이다.

## Issue Triage

**이슈 수행 목적**: pthread_create()/pthread_join() 반환값 검사를 != 0 기준으로 수정해 생성 실패와 미초기화 join을 차단한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-Tidy(bugprone-posix-return)가 330, 340행을 검출했고 소스로 확인했다.

**영향**: 다수 스레드 생성 시 EAGAIN 등으로 pthread_create()가 실패해도 오류 분기를 타지 않고 미초기화 thr_id[i]로 pthread_join()을 호출해 크래시한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`pthread_create()`와 `pthread_join()`은 성공 시 `0`, 실패 시 양수 `errno`를 반환한다. 그러나 `cas_runner.c` 330행과 340행은 모두 `< 0`으로 실패를 판정하고 있어 오류가 절대 감지되지 않으며, 생성 실패 시 `malloc`으로 할당된 미초기화 `thr_id[i]`가 340행 `pthread_join()`에 그대로 전달된다.

- **대상 함수**: `main()`
- **소스 위치**: `src/broker/cas_runner.c:330, 340` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-Tidy (`bugprone-posix-return`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`cas_runner` 실행 중 `pthread_create()`가 `EAGAIN` 등으로 양수 오류를 반환할 때 발생한다.

### 정적 분석 재현 명령

- Clang-Tidy: `clang-tidy -p build_preset_debug_gcc -checks='-*,bugprone-*' <source_file>`
