# [TC][seems-broken] cbrd_27239_roundtrip.sh: unloaddb 경고 로그의 기대 순서가 엔진이 내는 순서와 달라 판정 20~24가 매번 NOK가 된다

`shell/_40_guava/cbrd_27239_binary_format/cbrd_27239_roundtrip/cases/cbrd_27239_roundtrip.sh`

**한 줄 요약**: 2026-12-08에 `cbrd_27239_roundtrip.sh`에 unloaddb 경고 문구 검사(판정 20~24)가 추가된 뒤, 이 TC가 CBRD-27239 수정을 포함한 모든 엔진에서 매번 실패한다. 기대 파일은 경고를 t_par, t_ref, t_any 순으로 적지만 엔진은 t_any, t_par, t_ref 순으로 낸다. 이 이슈는 TC의 기대 순서와 엔진 출력 중 어느 쪽을 고칠지 정한다.

## Issue Triage

**이슈 수행 목적**: `cbrd_27239_roundtrip.sh`의 경고 검사(판정 20~24)가 같은 엔진에서 일관되게 통과하게 하고, 이 검사가 사양으로 정한 것(어떤 클래스가 텍스트로 기록되고 어떤 옵션이 무시되는지)만 확인하게 한다.

**이슈 수행 이유**: 이 검사는 2026-12-08 14:53 KST(cubrid-testcases-private-ex PR #5389, 커밋 `7171ae45f6`)에 develop에 들어갔다. 그 TC 리비전으로 돈 실행 69회가 모두 실패했고 통과는 0회다. 실패는 서로 다른 PR 50개와 develop 커밋을 직접 돌린 실행 15회에 걸쳐 있다. 실패한 실행마다 NOK가 난 판정(20~24)과 출력 내용이 같다. 실패한 엔진 커밋은 모두 CBRD-27239 수정(CUBRID/cubrid PR #8462, develop `e7f87ee8e9`)을 포함한다. 따라서 엔진 회귀나 낡은 PR base 때문이 아니라 TC의 기대값 문제로 보인다.

**영향**: develop 기반 PR의 `test_shell`이 이 TC 때문에 계속 실패한다. 재실행해도 결정적으로 다시 실패하므로 PR 작성자와 리뷰어는 PR마다 이 실패가 자기 변경과 무관하다는 것을 직접 확인해야 한다. 같은 스위트의 새 실패가 이 실패에 묻힐 위험도 있다. 판정 1~19는 통과하므로 바이너리 unload/load 자체가 깨진 것은 아니다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC 동작

이 TC는 클래스 `t_val`, `t_any`, `t_lob`, `t_par`, `t_ref`, `t_big`, `t_rnd`, `t_fnum`을 이 순서로 만든다(`schema.sql`). 그 DB를 SA 모드(`--data-format` 1, 2, `-t 0`, `-t 4`)와 CS 모드(`--data-format` 1, 2)로 unload하고 로그를 `u_S1.log`, `u_S2.log`, `u_S2t4.log`, `u_C1.log`, `u_S2t0.log`에 남긴다. 커밋 `7171ae45f6`이 스크립트 끝에 붙인 `warn_check`는 각 로그 전체를 다음 기대 파일과 `cmp`로 비교한다.

```text
warning: [dba.t_par] is referenced by an object type.
So for class [dba.t_par], '--data-format' option is ignored.
warning: [dba.t_ref] has object type.
So for class [dba.t_ref], <옵션 문구>.
warning: [dba.t_any] has set type of no element type.
So for class [dba.t_any], <옵션 문구>.
```

TC 주석은 이 순서를 "unloaddb warns, in this order"라고 적는다. 그러나 `unload_object.c`의 `process_class`는 클래스 목록(`class_table`)을 앞에서부터 돌면서 클래스마다 경고를 낸다. 그래서 경고 순서는 클래스 목록의 순서를 따르며, `schema.sql`이 만든 순서(`t_any`, `t_par`, `t_ref`)와 실제 출력이 일치한다(클래스 목록이 생성 순서를 따른다는 점은 추정이다).

### 증상

판정 1~19는 OK이고 20~24만 NOK다. 판정 20~24의 로그에는 기대 문구와 같은 6줄이 있지만 순서가 다르다.

```text
cbrd_27239_roundtrip-19 : OK
cbrd_27239_roundtrip-20 : NOK u_S1.log should hold the warnings of warn_expected.txt: warning: [dba.t_any] has set type of no element type. So for class [dba.t_any], '--thread-count' and '--data-format' options are ignored. warning: [dba.t_par] is referenced by an object type. So for class [dba.t_par], '--data-format' option is ignored. warning: [dba.t_ref] has object type. So for class [dba.t_ref], '--thread-count' and '--data-format' options are ignored.
cbrd_27239_roundtrip-21 : NOK u_S2.log should hold ... (같은 내용)
cbrd_27239_roundtrip-22 : NOK u_S2t4.log should hold ... (같은 내용)
cbrd_27239_roundtrip-23 : NOK u_C1.log should hold ... (같은 내용)
cbrd_27239_roundtrip-24 : NOK u_S2t0.log should hold ... ('--data-format' option is ignored. 문구로 같은 순서)
```

SA, CS, `-t 0`, `-t 4` 로그 모두 같은 순서(t_any, t_par, t_ref)다. 경고 문구 자체(어느 클래스가 텍스트로 기록되고 어느 옵션이 무시되는지)는 기대 파일과 일치한다.

### 발생 빈도 (2026-12-08 ~ 2026-12-09, develop 대상 CI)

- 커밋 `7171ae45f6`을 포함한 TC 리비전으로 돈 실행: 실패 69회, 통과 0회. 첫 실패 2026-12-08 18:35 KST, 마지막 확인한 실패 2026-12-09 13:52 KST.
- 실패 69회 중 PR 실행 54회(서로 다른 PR 50개), develop 커밋 직접 실행 15회. 69회 모두 판정 20~24가 NOK이고 로그 내용이 같다.
- 실패한 엔진 커밋 67개는 모두 `e7f87ee8e9`(CBRD-27239)를 포함한다. 마지막 3개(2026-12-09 13:22 ~ 13:52 KST)는 unloaddb 변경 CBRD-28240(CUBRID/cubrid PR #8677, develop `6b00f460e6`)도 포함하며 같은 순서로 실패한다.
- 같은 기간 통과 43회는 모두 `7171ae45f6`을 포함하지 않는 TC 리비전으로 돈 실행이다.
- 이 변경 전에는 PR 실행 2회(2026-12-01 PR #8851, 2026-12-07 PR #8992)만 실패했고 판정 번호와 내용이 달라 이 이슈의 대상이 아니다.

### 실패 예시

- <https://github.com/CUBRID/cubrid/actions/runs/47998046177> (PR #9004, shell shard 24, 2026-12-08, 처음 확인한 실패)
- <https://github.com/CUBRID/cubrid/actions/runs/48093277244> (develop 커밋 `1232b01395` 직접 실행, shell shard 13, 2026-12-09)
- <https://github.com/CUBRID/cubrid/actions/runs/48198438914> (PR #8878, shell shard 27, 2026-12-09, CBRD-28240 포함 엔진)

### ANALYSIS 확인 사항

- 기대 순서를 엔진의 실제 순서(t_any, t_par, t_ref)로 고칠지, 순서와 무관하게 비교(예: 두 쪽을 정렬해서 비교하거나 줄 단위 포함 여부로 확인)할지. 경고 순서는 사양이 아니라 클래스 목록의 순서일 뿐이라서, 후자가 클래스를 만드는 순서나 OID 배치가 바뀌어도 깨지지 않는다(후보이며 결정은 ANALYSIS에서 한다).
- PR #5389 작성자가 CI 파드 이미지에서 이 TC를 실행했다고 적었는데 그 환경에서는 기대 순서가 나왔는지. 나왔다면 엔진 빌드나 DB 상태 중 무엇이 클래스 목록의 순서를 바꾸는지, 안 나왔다면 검증을 어떻게 했는지.
- 클래스 목록이 실제로 생성 순서를 따르는지(`locator_get_all_mops`가 만드는 순서). 따르지 않고 다른 규칙이 있다면 그 규칙이 사양이어야 하는지.
- 수정 전까지 CI에서 이 TC를 어떻게 다룰지(제외 또는 유지).

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈).
- CBRD-27239: 이 TC가 검증하는 unloaddb 바이너리 모드 지원. 수정은 CUBRID/cubrid PR #8462로 develop에 들어갔고 이슈 상태는 Test다.
- CBRD-28179: 원소 타입 없는 컬렉션 클래스의 경고 조건을 바꾸자는 개선(Open). 이 TC의 `t_par`가 DONT_REUSE_OID 클래스라서 이 TC의 경고에는 직접 영향이 없을 것으로 보이나 확인하지 않았다.
- 같은 실패를 다루는 다른 이슈는 찾지 못했다(CBRD-27239, 원소 타입 없는 컬렉션, unloaddb 경고, roundtrip으로 검색).
