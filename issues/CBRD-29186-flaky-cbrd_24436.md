# [TC][flaky] cbrd_24436.sh: CCI 다중 스레드 case에서 DML 문장 하나가 오류를 반환해 간헐 실패한다

`shell/_38_fig/cbrd_24436/cases/cbrd_24436.sh`

**한 줄 요약**: `cbrd_24436.sh`의 case 7은 DML 스레드 50개와 MAX/MIN 조회 스레드 50개를 CCI로 동시에 돌리는데, 가끔 DML 문장 하나가 오류를 반환해 NOK가 된다. TC는 오류 코드를 출력하지 않고 서버 로그도 남지 않아, 예상 가능한 동시성 오류(잠금 대기, 교착 희생)를 TC가 결함으로 보는 것인지 엔진 오류인지 아직 가릴 수 없다. 이를 가릴 이슈다.

## Issue Triage

**이슈 수행 목적**: `cbrd_24436.sh` case 7이 같은 엔진·같은 TC에서 일관된 결과를 내게 하거나, DML 오류가 엔진 결함인지 판정한다.

**이슈 수행 이유**: 2026-12-07 ~ 2026-12-20 develop 대상 CI에서 실패 3회 / 통과 1,305회다. 실패는 PR #9041, develop 수동 실행 1회, PR #9328에서 나왔다. PR #9328의 같은 엔진 `0f7aeae448`에서는 다른 실행이 통과해 strict flaky 묶음이 1건이다. 세 실패 모두 DML 스레드 한 개의 문장 하나만 실패했고, 조회 스레드 오류는 없었다. 두 PR의 변경(B-tree overflow 키 재압축, 파서)은 이 시나리오와 관계가 없다.

**영향**: PR 작성자와 리뷰어가 엔진 변경과 무관한 `test_shell` 실패를 확인하고 재실행해야 한다. 엔진이 동시 DML 중 예상하지 못한 오류를 반환한 것이라면 실제 결함일 수 있다. 현재 보존된 근거로는 둘 중 어느 쪽인지 판정할 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### TC가 확인하는 내용

case 7("multi-threaded test by CCI driver")은 `test_max.c`를 빌드해 실행한다.

- DML 스레드 50개가 `m_cnt(m int not null)`(비고유 인덱스 `idx_m_cnt`)에 무작위 INSERT와 DELETE를 반복한다.
- 조회 스레드 50개가 `select (select MAX(m) from m_cnt where m>0), (select MAX(m) from m_cnt) from dual`과 MIN 버전을 반복한다.
- `cci_prepare` 또는 `cci_execute`가 음수를 반환하면 그 스레드는 한 줄을 출력하고 끝난다. case 7은 `test_max`가 아무것도 출력하지 않아야 OK다.

### 증상

세 실패 모두 case 7(`cbrd_24436-11`)이 NOK이고, DML 오류 한 줄만 출력됐다.

```text
cbrd_24436-11 : NOK
DML prepare error: insert into m_cnt values (57816)     (run 48031600223)
DML prepare error: insert into m_cnt values (98122)     (run 48580278146)
DML execute error: delete from m_cnt where m = 70910    (run 50206410289)
```

서버가 멈췄거나 CAS 전체가 실패했다면 여러 스레드가 오류를 냈을 것이므로, 한 연결의 한 문장만 실패한 것으로 보인다. `dml()`은 `err_code`와 `err_msg`를 출력하지 않고, 실패 시 서버·CAS 오류 로그도 보존되지 않아 어떤 오류였는지는 알 수 없다.

`test_max.c`에서 확인한 TC 쪽 약점은 다음과 같다.

1. 어떤 DML 오류든 재시도 없이 NOK로 본다. 동시성 테스트에서 예상할 수 있는 잠금 타임아웃이나 교착 희생도 NOK가 된다.
2. `main`은 반복 변수 `m`의 주소를 스레드 인자로 넘기고(`m = i * 2000; pthread_create(..., &dml, &m)`), 스레드는 시작할 때 `*(int *) arg`를 읽는다. 부하가 높으면 여러 DML 스레드가 같은 키 범위를 다뤄 경합이 커질 수 있다.
3. 2026-10-20 CUBRIDQA-1136에서 반복 간 대기가 0~1초에서 0~0.2초로 줄었다.

### 발생 빈도 (2026-12-07 ~ 2026-12-20, develop 대상 CI)

- 실패 3회 / 통과 1,305회(실패율 약 0.23%), PR 2개와 develop 수동 실행 1회
- strict flaky 묶음 1건: PR #9328, 엔진 `0f7aeae448`(run 50206410289 실패 / run 50235213819 통과)
- TC 파일은 2026-10-20(`5d551074de`, CUBRIDQA-1136) 이후 바뀌지 않았다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/48031600223 (PR #9041, shard 40, 2026-12-08)
- https://github.com/CUBRID/cubrid/actions/runs/48580278146 (develop 수동 실행, shard 40, 2026-12-10)
- https://github.com/CUBRID/cubrid/actions/runs/50206410289 (PR #9328, shard 42, 2026-12-18)

### ANALYSIS 확인 사항

1. `dml()`이 `err_code`와 `err_msg`를 출력하게 하고, 실패 시 서버·CAS 오류 로그를 남겨 실제 오류 코드를 확인한다.
2. 오류가 잠금 타임아웃이나 교착 희생처럼 동시 DML에서 예상할 수 있는 것이라면, TC가 그 오류를 재시도하거나 허용하도록 고친다. 그 밖의 오류라면 엔진 결함으로 분석하고 `QA Scenario`를 `Required`로 바꾼다.
3. 스레드 인자로 반복 변수 주소를 넘기는 부분을 스레드별 값으로 고칠지 정한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- CUBRIDQA-1136: 이 case의 반복 간 대기를 줄인 TC 변경(2026-10-20)
- 중복 검색(`CBRD`, `CUBRIDQA`)에서 이 TC의 간헐 실패를 다루는 이슈는 찾지 못했다.
