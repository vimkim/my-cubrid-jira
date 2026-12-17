# [OOS] CBRD-26929 이후 손상된 OOS stub을 만나면 heap_recdes_get_oos_refs가 오류를 설정하지 않고 -1을 반환한다

**한 줄 요약**: Internal LOB을 추가한 PR [#8884](https://github.com/CUBRID/cubrid/pull/8884)([CBRD-26929](https://jira.cubrid.org/browse/CBRD-26929))가 병합된 뒤 OOS 참조를 읽는 함수가 손상된 레코드에서 약속한 오류 `ER_HEAP_OOS_BAD_INLINE_HEADER`(-1396) 대신 -1을 반환하고 오류도 설정하지 않아, 단위 시험 `test_oos_vacuum_server` 가 항상 실패하므로 원래 오류를 다시 내도록 한다.

## Issue Triage

**이슈 수행 목적**: 손상된 OOS stub을 만난 `heap_recdes_get_oos_refs` 와 `heap_recdes_get_oos_references` 가 `ER_HEAP_OOS_BAD_INLINE_HEADER` 를 설정하고 반환하게 해서, 헤더에 적힌 계약과 단위 시험을 다시 만족시킨다.

**이슈 수행 이유**: `src/storage/heap_file.h` 의 주석은 이 경우 `ER_HEAP_OOS_BAD_INLINE_HEADER` 를 설정하고 반환한다고 정한다. #8884(`c1d6e687bf`)가 내부 구현을 바꾸면서 오류를 설정하지 않는 파서를 부르게 되어 계약이 깨졌다. develop `71fa3bcf84` 의 OOS 단위 시험을 켠 debug 빌드에서 세 번 모두 재현됐다.

**영향**: OOS 단위 시험을 켠 debug 빌드에서 `test_oos_vacuum_server` 가 항상 실패하고, 프로그램이 중간에 끝나 뒤에 있는 시험은 실행되지 않는다. 코드를 읽어 보면 손상된 레코드를 UPDATE하거나 삭제할 때 debug 서버는 `ASSERT_ERROR ()` 에서 멈추고, release 서버는 원인을 알 수 없는 -1만 돌려줄 수 있다. 이 서버 동작은 실행해서 확인하지 않았다. 정상 레코드에는 영향이 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

OOS stub은 레코드 밖에 저장한 큰 값을 가리키는 고정 길이 참조다. 레코드를 바꾸거나 지울 때 서버는 레코드에 든 stub을 모두 읽어 어떤 OOS 값을 정리할지 정한다. stub 필드의 길이가 맞지 않으면 레코드가 손상된 것이므로, 다음 컬럼의 바이트를 잘못 읽지 않고 -1396 오류를 내야 한다([CBRD-26950](https://jira.cubrid.org/browse/CBRD-26950)).

| 구분 | #8884 이전 | #8884 이후 |
| --- | --- | --- |
| stub을 읽는 함수 | `heap_oos_parse_inline_ref` | `heap_oos_parse_inline_stub` |
| 손상된 stub의 반환값 | -1396 | -1 (`ER_FAILED`) |
| `er_set` 호출 | 함 | 하지 않음 |

`heap_recdes_get_oos_refs_impl` 은 이제 `heap_recdes_get_oos_slots` 를 거쳐 `heap_oos_parse_inline_stub` 을 부르고, 받은 -1을 그대로 돌려준다. 같은 파서를 쓰는 `heap_oos_validate_disk_record` 는 호출한 쪽에서 -1396을 설정하므로 영향이 없다.

OOS 값을 정리하는 `src/storage/heap_oos.cpp` 의 코드는 두 함수가 실패하면 바로 `ASSERT_ERROR ()` 를 부른다. 오류가 설정되지 않은 상태에서는 debug 빌드의 assert에 걸린다.

## Test Build

- develop `71fa3bcf84`, debug 빌드, `UNIT_TEST_OOS=ON`

## Repro

```bash
ctest -R '^test_oos_vacuum_server$' --output-on-failure
```

실패하는 시험은 `OosVacuumCodePathServer.HeapRecdesGetOosRefsRejectsShortFieldBeforeAnotherAttribute` 다(`unit_tests/oos/test_oos_vacuum_server.cpp:362`).

## Expected Result

- `heap_recdes_get_oos_refs` 가 -1396을 반환하고 `er_errid ()` 도 -1396이다.

## Actual Result

```text
../unit_tests/oos/test_oos_vacuum_server.cpp:362: Failure
Expected equality of these values:
  heap_recdes_get_oos_refs (&rec, extracted)
    Which is: -1
  -1396
```

이어서 프로그램이 SIGTRAP으로 끝난다.

## Additional Information

- 현재 gha-ci는 OOS 단위 시험을 실행하지 않아 CI에서는 이 실패가 보이지 않는다.
- 실패한 시험보다 뒤에 있는 시험의 결과는 확인하지 못했다.
