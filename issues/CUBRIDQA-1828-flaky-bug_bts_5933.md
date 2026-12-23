# [TC][flaky] bug_bts_5933.sh: ulimit -v 제한 안에서 코어 분석 도구(java)가 실행되지 못하면 의도한 코어가 남아 실패한다

`shell/_06_issues/_12_1h/bug_bts_5933/cases/bug_bts_5933.sh`

**한 줄 요약**: `bug_bts_5933.sh`가 가상 메모리를 제한한 셸에서 java로 된 코어 분석 도구를 실행해, 노드의 여유 메모리가 적으면 분석이 실패하고 TC가 일부러 만든 코어를 지우지 못해 실패하므로, 코어 정리를 메모리 제한과 분리할 이슈다.

## Issue Triage

**이슈 수행 목적**: `bug_bts_5933.sh`가 CI 노드의 여유 메모리와 관계없이, 의도한 서버 기동 실패에서 생긴 코어를 정리하고 일관된 결과를 내게 한다.

**이슈 수행 이유**: 2026-12-10 ~ 2026-12-23 develop 대상 CI에서 2번 실패하고 1,374번 통과했다. 두 실패는 모두 2026-12-23에 났고, 하나는 develop 실행이다. PR #9305에서는 같은 엔진 빌드가 한 번 실패하고 한 번 통과했다. 두 실패의 로그가 같은 원인을 보여 준다.

**영향**: 실패가 "core file or fatal error found"로 보고되므로, PR 작성자와 리뷰어가 서버 크래시로 여기고 콜스택부터 조사하게 된다. 이 코어는 TC가 의도한 메모리 부족에서 나온 것이고 TC의 판정 자체는 `OK`이므로, 이 실패는 제품 결함을 가리키지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### 증상

TC의 판정은 `OK`지만, 테스트가 끝난 뒤 남은 코어가 발견되어 NOK가 된다.

```text
bug_bts_5933-1 : OK
 : NOK found core file on host ...
 : NOK found fatal error on host ...
Out of virtual memory: unable to allocate 5371330560 memory bytes.
LOG FATAL ERROR: log_def_trantable
```

코어를 분석하는 단계에서 java가 시작하지 못한다.

```text
+ size=5
+ change_db_parameter data_buffer_size=5G
+ ulimit -v 5242880
...
+ analyzer.sh ./core.11935
Exception in thread "main" java.lang.UnsatisfiedLinkError: .../libsystemconf.so: failed to map segment from shared object
+ grep net_server_start analyzer.log
+ write_ok
```

### 원인

1. TC는 `free -g`로 읽은 여유 메모리에 1GB를 더해 `data_buffer_size`와 `ulimit -v`를 같은 값으로 정한다. 서버는 버퍼를 할당하지 못해 기동에 실패하고 코어를 남긴다. 여기까지는 TC가 의도한 동작이다.
2. TC는 `analyzer.sh`의 출력에 `net_server_start`가 있을 때만 코어를 지운다. `analyzer.sh`는 java 프로그램이고, `ulimit -v`를 건 같은 셸에서 실행되므로 같은 제한을 받는다.
3. 실패한 두 실행은 여유 메모리가 4GB여서 제한이 5GB였다. 이 제한에서 java가 공유 라이브러리를 매핑하지 못해 분석 결과가 비었고, 코어가 남았다.
4. TC는 `SKIP_CHECK_FATAL_ERROR=TRUE`로 로그의 FATAL ERROR 검사를 건너뛰지만, 코어 검사는 그대로 동작하므로 실패한다.

통과한 실행의 여유 메모리 값은 CI 기록에 남지 않아, 몇 GB부터 통과하는지는 확인하지 못했다.

### 발생 빈도 (2026-12-10 ~ 2026-12-23, develop 대상 CI)

- 실패 2회 / 통과 1,374회(실패율 약 0.1%)
- 2026-11-01 이후 같은 TC의 실패는 이 2회뿐이다.
- 실패한 실행은 71초와 77초가 걸렸다. 2026-12-21 이후 통과한 실행의 중앙값은 약 7초다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/51368075160 (develop `0669e05cb1`, shard 03, 2026-12-23)
- https://github.com/CUBRID/cubrid/actions/runs/51259629693 (PR #9305, shard 17, 2026-12-23. 같은 엔진의 run 51272130287은 통과)

### ANALYSIS 확인 사항

1. `ulimit -v`를 서버 기동에만 적용하고(예: 서브셸) 코어 분석과 삭제는 제한 밖에서 실행하면 충분한지 확인한다.
2. 분석에 실패했을 때 코어를 어떻게 처리할지 정한다. 의도하지 않은 코어를 숨기지 않아야 한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- 중복 검색(`CBRD`, `CUBRIDQA`)에서 이 TC의 간헐 실패를 다루는 이슈는 찾지 못했다.
