조사를 마치고 이 이슈를 종결합니다 (Resolution: Done).

- 결정: §1 원칙(heap 레코드는 REC_BIGONE이 될 수 없고, 예외는 클래스 객체 레코드 하나)은 2026-12-04 코멘트로 승인되었습니다.
- 후속 작업
  - Phase 1·2 (시스템 카탈로그 OOS 전환): CBRD-28567 (PR #8899)
  - SA compactdb -S 경로와 클래스 객체 외 REC_BIGONE debug assert: CBRD-27924 (PR #8845)
  - 선행 조건, 클라이언트 fetch 이중 읽기 수정: CBRD-28550
- 남은 질문은 CBRD-28567에서 다룹니다.
  - guava DB in-place 업그레이드 시 카탈로그에 남는 REC_BIGONE과 Phase 3 분기 정리 가능성
  - 2026-12-04 코멘트의 보강 제안 5개 (제외 조건의 최초 배경, root class와 일반 카탈로그의 예외 구분, 카탈로그별 적용 범위, WAL/Recovery·HA 영향, 후속 항목 구분)
- 본문 §8.1의 호출 함수를 고쳤습니다. catalog_class.c는 heap_insert_logical()을 호출하지 않고, catcls_insert_instance()도 heap_update_logical()로 삽입합니다(develop 3d9a7b4ea8 기준 3955, 4285, 4545행). §8.4에는 test_oos_trigger_threshold.sh의 리비전(f729ca4c24, 마지막 변경 a09a504592)과 sha1을 적었습니다.
