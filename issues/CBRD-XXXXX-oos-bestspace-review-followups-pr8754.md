# [OOS] PR #8754 리뷰의 비차단 의견 처리: best[] 중복 기록, Phase B 바쁜 후보 미기록, publisher의 0 공간 공개와 오류 덮어쓰기, 낡은 주석

**한 줄 요약**: CUBRID/cubrid PR #8754(CBRD-28378)의 승인 리뷰에서 H2SU 님이 남긴 비차단 의견 6건(best[] 중복, Phase B 바쁜 후보 미기록, claim 뒤 롤백 시 hint 소실, 낡은 주석, 0 공간 공개, publisher 소멸자의 `er_set` 덮어쓰기)을 작성자가 후속으로 고치기로 했으나 추적 이슈가 없어, 이를 하나로 모아 처리하는 후속 이슈다.

## Issue Triage

**이슈 수행 목적**: OOS 빈 공간 hint(best[]와 전역 hash)가 같은 페이지를 중복으로 가리키거나 가득 찬 페이지로 자리를 채우지 않게 하고, insert 실패 시 원래 오류가 보존되게 하며, 바뀐 공개 시점과 맞지 않는 주석을 바로잡는다.

**이슈 수행 이유**: PR #8754는 hint 공개를 page latch 아래로 옮겼다. 리뷰어는 교착이나 데이터 오류는 없다고 보고 승인했지만, 공간 효율과 주석에 관한 의견 6건을 남겼다([리뷰](https://github.com/CUBRID/cubrid/pull/8754#pullrequestreview-6188127022)). 작성자는 "후속에서 함께 고치겠다"고 답했고([답글](https://github.com/CUBRID/cubrid/pull/8754#issuecomment-7542938097)), 강제 머지 자동 확인도 후속 이슈 등록 여부 확인을 요청했다([댓글](https://github.com/CUBRID/cubrid/pull/8754#issuecomment-7555259054)). 아래 항목은 develop `0e61c6cdb8`(2026-12-14)에 그대로 남아 있다.

**영향**: 대부분 공간 효율 문제다. best[] 10칸 일부가 같은 페이지의 낡은 사본으로 채워지거나, 남은 공간이 0인 페이지가 전역 hash 1000칸을 차지하면 재사용할 수 있는 페이지를 찾지 못하고 새 페이지를 할당하는 시점이 빨라진다. 중복 키 오류처럼 문장 롤백이 잦은 INSERT 부하에서는 claim한 페이지의 hint가 사라져 같은 효과가 난다(리뷰어가 코드로 추적, 재현하지 않음). publisher 소멸자의 오류 덮어쓰기는 insert가 실패한 원인을 사용자와 로그에서 `ER_OUT_OF_VIRTUAL_MEMORY` 로 바꿔 보일 수 있다(코드로만 확인). 데이터 손상이나 교착은 보고되지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 리뷰어 제안과 작성자 답글의 방향은 아래에 후보로 적는다.

---

## AI-Generated Context

## Description

### 항목별 현재 상태

줄 번호는 develop `0e61c6cdb8` 기준이다. "코드 확인"은 이번에 develop 소스에서 해당 코드를 다시 확인한 것이고, 동작 영향은 리뷰어의 코드 추적에 근거한다.

| # | 항목 | develop 위치 | 상태 | 리뷰어 제안 / 작성자 답 |
|---|---|---|---|---|
| 1 | best[] 중복 기록 | `oos_file.cpp:1152-1175` `oos_stats_update_internal()` | 코드 확인. 첫 빈 칸에서 멈춰 뒤쪽 칸의 같은 VPID를 확인하지 않는다. PR #8754가 claim 때 best[] 칸을 비우므로(`oos_stats_withdraw_hints()`) 빈 칸이 중간에 자주 생긴다 | 빈 칸을 고르기 전에 배열 전체에서 같은 VPID를 먼저 찾는다 |
| 2 | Phase B 바쁜 후보 미기록 | `oos_file.cpp:812-816` | 코드 확인. `found_in_hash` 일 때만 `busy_vpids` 에 넣는다. hash에 hint가 없을 때(재시작 직후, hash 포화) 한 조회가 같은 바쁜 페이지를 두 번 시도할 수 있다 | Phase B 후보도 개수 한도 안에서 기록하고, `assert` 는 hash 후보에만 건다 |
| 3 | claim 뒤 롤백 시 hint 소실 | `oos_file.cpp:606-619` 주석 | 코드 확인. 주석이 받아들인 비용 두 가지에 이 경로가 없다. claim 때 hash와 best[] hint를 회수하고 publisher는 hash에만 다시 공개하는데, 롤백(`oos_rv_delete_chunk`)이 hash hint를 지우면 그 페이지는 다음 delete가 공개할 때까지 찾을 수 없다 | 주석에 이 경로를 적는다. 필요하면 publisher가 best[]에도 다시 공개한다 |
| 4 | 낡은 "latch를 놓은 뒤 공개" 주석 | `oos_file.cpp:3648`, `unit_tests/oos/test_oos_bestspace.cpp:486`, `:554` | 코드 확인. 지금은 unfix 직전, latch 아래에서 공개한다 | 주석을 현재 순서에 맞춘다 |
| 5 | "한 페이지의 공개는 모두 그 latch 아래" 주석의 예외 | `oos_file.cpp:2441` 등, sync 경로 `oos_stats_sync_bestspace()`(`:967`) | 리뷰 시점 기준 지적. sync 경로는 unfix 뒤에 공개하므로 주석이 성립하지 않는다 | 예외로 적거나 범위를 insert/delete로 좁힌다 |
| 6 | publisher의 0 공간 공개 | `oos_file.cpp:2458-2467` | 코드 확인. 남은 공간이 0이어도 `oos_stats_add_bestspace()` 를 부른다. delete 쪽은 `freespace > 0` 일 때만 공개한다(`:1203`) | delete처럼 `freespace > 0` 일 때만 공개한다 |
| 7 | publisher 소멸자의 `er_set` 덮어쓰기 | `oos_file.cpp:2458-2467`, `:427` | 코드 확인. 소멸자는 실패 경로에서도 돌고, `oos_stats_add_bestspace()` 가 entry malloc에 실패하면 `er_set (... ER_OUT_OF_VIRTUAL_MEMORY ...)` 을 한다. 소멸자에 `er_stack_push ()`/`er_stack_pop ()` 이 없다 | 소멸자 안을 `er_stack_push ()`/`er_stack_pop ()` 으로 감싼다 |

리뷰어는 4번과 5번을 한 항목("그 밖에"의 주석 두 건)으로, 봇 댓글은 전체를 6건으로 셌다. 이 표는 확인하기 쉽게 나눈 것이다.

### CBRD-27213과의 관계

작성자 답글은 best[]와 legacy hash를 CBRD-27213(bestspace를 heap 재설계 기반으로 전환, Open, CBRD-28508 하위)에서 없앨 예정이며, 그 작업이 먼저 진행되면 1~3번을 그쪽에서 처리하겠다고 했다. CBRD-27213 본문은 "이 이슈가 끝나기 전까지 OOS legacy 경로는 고치지 않는다"고 정해 두었다. 1~3번은 그 legacy 경로(best[], hash, Phase B 탐색)를 고치는 일이라 이 방침과 부딪친다. 다만 1번은 PR #8754가 best[]에 빈 칸을 만들면서 guava에서 더 자주 생기게 되었다.

4~7번은 PR #8754가 새로 넣은 publisher와 주석에 대한 작은 수정이고, bestspace 구조와 무관하다. CBRD-27213은 다음 릴리스 대상 EPIC 아래에 있어 일정도 다르다. 그래서 이 이슈를 따로 둔다. CBRD-27213이 먼저 끝나면 1~3번은 그 결과로 닫는다.

### ANALYSIS에서 정할 것

- 1~3번을 guava에서 고칠지(CBRD-27213의 "legacy 경로는 고치지 않음" 방침의 예외로), CBRD-27213으로 넘길지
- 3번에서 publisher가 best[]에도 다시 공개할지. 공개하려면 파일의 모든 insert가 latch하는 header page를 조건부로 fix해야 한다(현재 주석이 이 비용을 이유로 공개하지 않는다고 적음)
- 6번의 0 공간 기준을 delete와 같은 `spage_max_space_for_new_record` 로 볼지

### 관련 이슈

- CBRD-28378: 원 이슈(PR #8754, 2026-12-09 머지)
- CBRD-27213: best[]와 legacy hash 제거 예정(1~3번이 그쪽에서 사라질 수 있음)
- CBRD-28277: PR #7990 최종 리뷰의 소규모 수정 묶음. 같은 방식의 리뷰 후속 묶음이지만 다른 PR, 다른 항목이다.
