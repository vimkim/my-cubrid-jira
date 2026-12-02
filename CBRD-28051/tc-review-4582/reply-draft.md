리뷰 감사합니다. sql/rules/writing-rules.md의 New TC 절에 맞춰 고쳤습니다. 문장(쿼리)은 하나도 바꾸지 않았고 라벨, 머리 블록, 주석 위치만 바꿨습니다. 리뷰 본문의 -1426은 엔진 쪽에서 오류 코드가 ER_SM_FIXED_PART_EXCEEDS_MAX_RECORD_SIZE (-1428)로 바뀌어 라벨에도 -1428로 적었습니다.

커밋은 sql/AGENTS.md에 따라 파일 묶음별로 나눴습니다.
- `Revise testcase for cbrd_28051: label each case and list the cases in Coverage`
- `Revise testcase for 1003: add a header block and case labels`
- `Revise testcase for cbrd_26659_oos_bigone: make Cases 1 and 2 say that their table does not exist`

이어서 엔진 PR(#8844)의 리뷰 요청(상속 DDL에도 FORCE_INLINE 행 검사)을 반영하면서, 같은 규칙으로 새 TC를 따로 추가했습니다.
- `Add sql testcase for cbrd_28051: reject inheritance DDL that a FORCE_INLINE row cannot hold`

## 파일별 변경

**cbrd_28051_fixed_part_ddl.sql / .answer**
- 케이스 14개(Case 1~14)마다 `evaluate 'Case N: <기대 동작>; result = ...';` 라벨을 달고, 머리 블록 `Coverage:`를 같은 번호 목록으로 바꿨습니다.
- "one byte more is rejected" 같은 기대 결과 주석은 라벨의 `result =`로 옮겼습니다(예: `Case 2: ...; result = -1428 and no table`). `32 + 4 + 4 + 16196 = 16236` 같은 바이트 계산 주석은 전제로 남겼고, 한도를 1바이트 넘는 Case 2와 Case 4에도 같은 계산(16237 bytes)을 적었습니다.
- 답 파일: +56줄 / -0줄. 라벨 14개의 줄(라벨당 4줄)만 늘었고, 쿼리 결과와 오류 코드는 모두 그대로입니다.

**cbrd_28051_force_inline_add_column.sql / .answer**
- 케이스 9개(Case 1~9)에 라벨을 달고 Coverage를 번호 목록으로 바꿨습니다.
- "fails: row 1 would need 16356 bytes"는 Case 1 라벨의 `result = -1397`로 옮기고, `with pad bit(1600), row 1 would need 16356 bytes`라는 바이트 계산만 전제 주석으로 남겼습니다. "a small column still fits", "without the large row, the ALTER succeeds"도 Case 2, Case 3 라벨로 옮겼습니다.
- 답 파일: +36줄 / -0줄. 라벨 줄만 늘었습니다.

**cbrd_28051_self_ref_drop_super.sql / .answer**
- 머리 블록에 없던 `Coverage:`를 넣고(Case 1~4), 케이스마다 라벨을 달았습니다.
- "... = 16244 bytes is rejected", "... = 16236 bytes is accepted and stores a row"에서 결과 부분은 라벨로 옮기고 바이트 계산만 주석으로 남겼습니다.
- 답 파일: +16줄 / -0줄. 라벨 줄만 늘었습니다.

**_01_object/_01_type/_002_bit_varbit/cases/1003.sql / 1003.answer** (이 PR에서 바꾸는 기존 TC)
- 첫 줄 `--` 설명을 머리 블록으로 바꿨습니다. 머리 블록에는 이 TC가 무엇을 확인하는지, CBRD-28051 이후 BIT(1073741823) 테이블이 CREATE에서 -1428로 거부되는 이유를 적고, Case 1과 Case 2를 Coverage에 넣었습니다.
- 두 CREATE CLASS 앞에 라벨을 달았습니다(`Case 1: ... rejected; result = -1428`, `Case 2: the same definition with a BIT(100000) col1 is created`). 기대 결과를 적은 기존 주석은 Case 1 라벨로 옮기고, Case 2 앞에는 전제(`col1 is bit(100000), 12500 bytes, which fits in one page`)만 남겼습니다.
- 답 파일: +8줄 / -0줄. 라벨 두 개의 줄만 늘었습니다. 이 PR의 앞선 커밋에서 바뀐 `Error:-1428`과 두 번째 CREATE의 `0`은 그대로입니다.

**_36_guava/cbrd_26659/cases/cbrd_26659_oos_bigone.sql / .answer** (이 PR에서 바꾸는 기존 TC)
- CBRD-28051 이후 t_oos_big_over의 CREATE가 -1428로 실패하므로, Case 1과 Case 2의 INSERT/SELECT는 테이블이 없어 `Error:-493`을 냅니다. 그런데 라벨과 Coverage는 여전히 "INSERT가 거부되고 행을 남기지 않는다; result = error"라고 적고 있어서, 답 파일이 보여 주는 내용으로 바꿨습니다(`... fails because its CREATE was rejected with -1428; result = -493, no table`).
- CREATE 위 주석에 있던 오류 코드(-1428)는 라벨로 옮기고, "Cases 1 and 2 find no table"이라는 전제만 남겼습니다.
- 답 파일: +2줄 / -2줄. Case 1, Case 2 라벨 두 줄만 바뀌었습니다. Case 3~7은 바꾸지 않았습니다.

**cbrd_28051_force_inline_inheritance.sql / .answer** (새 TC)
- 엔진 PR이 `ALTER ... ADD SUPERCLASS`, `INHERIT x OF y`, `DROP SUPERCLASS`, 상위 클래스 컬럼의 `DROP COLUMN`/`RENAME COLUMN`, 상위 클래스의 `DROP TABLE` 에도 FORCE_INLINE 행 검사를 하도록 바뀌어서 추가한 TC입니다.
- 머리 블록에 `Coverage:` Case 1~10을 두고 케이스마다 `evaluate 'Case N: ...; result = ...';` 라벨을 달았습니다. 기대 결과는 주석이 아니라 라벨에만 적었습니다.
- Case 1은 대조용 `ADD COLUMN`, Case 2~7은 위 DDL 6종입니다. 모두 `Error:-1397`로 거부되고, 스키마(`db_attribute`, `db_direct_super_class`)가 그대로이며 그 행의 UPDATE가 성공함을 확인합니다. Case 8~9는 큰 행을 지운 뒤 같은 DDL이 허용되는 경우, Case 10은 넓어지는 하위 클래스를 같은 `DROP TABLE` 에서 함께 지우는 경우입니다.
- 답 파일의 `Error:` 줄은 Case 1~7의 DDL 바로 다음 7줄뿐이고 모두 -1397입니다. 시작과 끝에서 `drop table if exists` 로 정리합니다(하위 클래스부터).

## 확인
설치된 CBRD-28051 debug 빌드(0b5698b5d8)로 CTP를 돌렸습니다. 고치기 전 답 파일과 새 결과를 비교해 보니 라벨 줄을 빼면 다섯 파일 모두 같았습니다. 새 답 파일로 다시 돌린 결과는 cbrd_28051 디렉터리 3/3, 1003 1/1, cbrd_26659_oos_bigone 1/1 모두 통과입니다.

새 TC를 포함해 `sql/_36_guava/cbrd_28051` 디렉터리 4/4, 1003 1/1, cbrd_26659_oos_bigone 1/1, 회귀 확인용 `sql/_01_object/_07_alteration` 70/70이 엔진 변경(171a4991d1) 빌드에서 통과했습니다.
