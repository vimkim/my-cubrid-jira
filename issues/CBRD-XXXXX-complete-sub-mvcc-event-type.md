# [MVCC] complete_sub_mvcc가 m_last_completed_mvccid에 이벤트 종류를 덮어써 진단 정보가 틀린다

**한 줄 요약**: 엔진 구조 감사(develop `dd84074ab8`) 중 발견한 결함으로, sub-transaction 완료 시 MVCC 테이블의 마지막 완료 MVCCID 필드에 이벤트 종류 값(`SUBTRAN`)을 덮어써 진단용 상태가 틀리게 기록되는 문제를 다룬다.

## Issue Triage

**이슈 수행 목적**: MVCC 테이블의 "마지막 완료 트랜잭션" 진단 정보가 sub-transaction 완료 때도 올바른 MVCCID와 이벤트 종류를 담게 한다.

**이슈 수행 이유**: `mvcctable::complete_sub_mvcc`는 `m_last_completed_mvccid`에 MVCCID를 넣은 직후 같은 필드에 `mvcc_trans_status::SUBTRAN`을 다시 넣는다. 일반 완료 경로인 `complete_mvcc`는 두 번째 값을 `m_event_type`에 넣으므로, 이 줄은 필드 이름을 잘못 쓴 것으로 보인다.

**영향**: 이 필드는 정보 제공용이라고 명시되어 있어 visibility와 vacuum 판단에는 영향이 없다. 영향은 dump나 디버깅에서 마지막 완료 MVCCID가 `SUBTRAN`의 enum 정수값으로 보이고 이벤트 종류가 갱신되지 않아, MVCC 관련 문제를 조사하는 개발자가 잘못된 정보를 볼 수 있다는 데 그친다. 정적 코드 확인 결과다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

[mvcc_table.cpp:610-613](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/transaction/mvcc_table.cpp#L610-L613):

```c
  // update current trans status
  m_current_trans_status.m_active_mvccs.set_inactive_mvccid (mvccid);
  m_current_trans_status.m_last_completed_mvccid = mvccid;
  m_current_trans_status.m_last_completed_mvccid = mvcc_trans_status::SUBTRAN;
```

비교 대상인 `complete_mvcc`([mvcc_table.cpp:542-543](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/transaction/mvcc_table.cpp#L542-L543))는 MVCCID를 `m_last_completed_mvccid`에, 이벤트 종류를 `m_event_type`에 넣는다. 두 필드는 선언 주석에서 정보 제공용이라고 밝힌다([mvcc_table.hpp:54-55](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/transaction/mvcc_table.hpp#L54-L55)).

### 영향 범위

- 같은 코드가 `release/10.2`부터 `release/11.4`까지의 브랜치에 있다(소스 비교만 했고 실행 검증은 없다).
- 2019-04-17 커밋 `793191ec57`(CBRD-22828, MVCC table refactoring)에서 들어왔다.

### Expected Result

sub-transaction 완료 뒤 `m_last_completed_mvccid`는 완료된 MVCCID이고, `m_event_type`은 `SUBTRAN`이다.

### Actual Result (정적 분석)

`m_last_completed_mvccid`는 `SUBTRAN`의 정수값이 되고, `m_event_type`은 이전 값으로 남는다.

### ANALYSIS 확인 사항

- 이 필드를 읽는 코드(dump, 디버그 출력, 테스트)가 있는가. 없다면 단독 이슈 대신 관련 MVCC 수정에 함께 묶을지 triage가 결정한다.

## 관련 이슈

- 중복 조회(2026-12-13, CBRD 공개 색인, 후보 20건씩 두 번)에서 같은 결함을 다룬 이슈는 찾지 못했다.

### 분류 제안

- JIRA 유형: Correct Error (진단 정보 오류, 낮은 영향)
- Component: MVCC
- Affects Version/s: `10.2`와 Affects Later Versions 체크를 제안한다. 근거는 유지보수 브랜치의 동일 소스이며 실행 검증은 없다.
