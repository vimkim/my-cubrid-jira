# [OOS] 실제 vacuum OOS 단위 시험 5개가 ctest에 등록되지 않아 어디서도 실행되지 않는다

**한 줄 요약**: CBRD-28377(PR #8757)을 검증하던 중, `test_oos_real_vacuum_server` 에 정의된 vacuum의 OOS 알림 처리 시험 5개가 `unit_tests/oos/CMakeLists.txt` 의 어떤 ctest 항목에도 들어 있지 않은 것을 확인했다. 이 이슈는 이 시험들이 ctest로 실행되게 하는 것을 다룬다.

## Issue Triage

**이슈 수행 목적**: vacuum이 UPDATE가 버린 OOS chain을 회수하는 알림 처리(`RVOOS_NOTIFY_VACUUM`)의 시험이 ctest로 실행되어, 이 동작이 깨지면 CI와 개발자의 로컬 ctest에서 드러난다.

**이슈 수행 이유**: OOS 단위 시험은 실행 파일 하나에 여러 시험을 두고, ctest 항목마다 `--gtest_filter` 로 실행할 시험을 고른다. 아래 5개 시험은 어떤 필터에도 들어 있지 않아, ctest 전체를 돌려도 실행되지 않는다. 이 시험들은 알림 전용 log block 생성, 블록 순서, heap 헤더 조회 실패 중의 알림 회수 deferral(CBRD-27933) 같은 회수 경로를 지킨다. CBRD-28377은 같은 알림 경로에 일시적 오류 deferral을 더했다.

**영향**: 이 시험이 지키는 동작이 깨져도 CI와 로컬 ctest가 통과하므로, 회귀가 리뷰를 지나 develop에 들어갈 수 있다. 실제로 놓친 회귀가 있었는지는 확인하지 않았다. 5개 시험이 현재 develop에서 통과하는지도 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 등록되지 않은 시험 (develop `26c69b7c69`)

`unit_tests/oos/test_oos_real_vacuum_server.cpp` 에 정의되었지만 `unit_tests/oos/CMakeLists.txt` 의 `--gtest_filter` 어디에도 없는 시험:

- `OosRealVacuum.NotifyOlderThanBlockOldestKeepsBlockOrderAndDrains`
- `OosRealVacuum.NotificationOnlyBlockIsProducedAndVacuumed`
- `OosRealVacuumHeaderHeld.UpdateNotificationDeferredWhileHeaderHeldThenReclaimed`
- `OosRealVacuumHeaderHeld.UpdateNotificationDeferralLeavesRestOfBlockToVacuum`
- `OosRealVacuumHeaderHeld.FailingHeapNotificationsCostOneLookupPerRun`

같은 파일의 `OosRealVacuumUpdateNotify.*` 3개도 develop에서는 등록되어 있지 않다. 이 3개는 열려 있는 [CUBRID/cubrid#8493](https://github.com/CUBRID/cubrid/pull/8493)([CBRD-28281](https://jira.cubrid.org/browse/CBRD-28281))이 `test_oos_real_vacuum_update_notify` 로 등록하므로 이 이슈에서 뺀다.

[CBRD-28388](https://jira.cubrid.org/browse/CBRD-28388)은 `add_test()` 가 아예 없는 단위 시험 모듈 12개를 다루고, `oos` 모듈은 등록된 쪽으로 분류한다. 이 이슈는 등록된 실행 파일 안에서 필터에 빠진 개별 시험을 다루므로 범위가 겹치지 않는다.

### ANALYSIS에서 확인할 것

- 5개 시험이 develop에서 통과하는지. 통과하지 않으면 원인을 기록한다.
- 등록할 ctest 항목과 실행 환경. `OosRealVacuumHeaderHeld.*` 는 `OOS_HEADER_HELD_ENV`(page latch timeout 2000ms, fault injection 800000, vacuum worker 1개)에서 돌아야 하므로 `test_oos_real_vacuum_latch_timeout` 계열에 넣는 것이 자연스럽다. `OosRealVacuum.*` 2개는 `test_oos_real_vacuum_rows` 또는 `test_oos_real_vacuum_snapshots` 가 후보다. 실행 시간과 timeout(60초)도 함께 본다.
- 일부러 뺐던 시험인지. 그렇다면 그 이유를 기록하고, 시험을 지우거나 비활성화로 표시한다.
- 같은 방식으로 빠진 시험이 다른 OOS 시험 실행 파일에도 있는지.

## Definition of done

- 5개 시험이 ctest 항목에 등록되어 debug 빌드의 ctest에서 통과한다. 통과하지 않는 시험은 원인과 처리(수정 또는 제거)를 기록한다.
