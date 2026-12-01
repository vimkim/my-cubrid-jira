# [OOS] 클라이언트 객체 fetch에서 copy area보다 큰 OOS 레코드의 chunk를 두 번 읽는 문제

**한 줄 요약**: `CBRD-28537` POC 측정 중, 클라이언트가 copy area(약 한 페이지)보다 큰 OOS 레코드를 fetch하면 서버가 OOS chunk를 모두 읽은 뒤에야 공간 부족(`S_DOESNT_FIT`)을 판단해, 재시도에서 같은 chain을 한 번 더 읽는다는 것을 확인했다. 이 이슈는 chunk를 읽기 전에 확장 크기를 판단해 중복 읽기를 없애는 것을 다룬다.

## Issue Triage

**이슈 수행 목적**: 클라이언트 workspace로 OOS 레코드를 가져올 때 OOS chain을 한 번만 읽게 하여, copy area보다 큰 OOS 레코드의 fetch 비용을 heap overflow(`REC_BIGONE`) 수준 이하로 낮춘다. 결과 데이터와 기존 `S_DOESNT_FIT` 재시도 프로토콜은 그대로 유지한다.

**이슈 수행 이유**: 서버는 OOS 레코드를 클라이언트로 보내기 전에 inline OOS stub을 실제 값으로 확장한다. 현재는 모든 chunk를 읽어 레코드를 조립하는 단계에서야 copy area 크기와 확장 길이를 비교한다. 공간이 부족하면 읽은 내용을 버리고 `S_DOESNT_FIT`을 반환하며, 클라이언트는 area를 키워 다시 fetch하므로 chain 전체를 두 번 읽는다. inline stub에 값의 전체 길이가 이미 들어 있으므로, chunk를 읽기 전에 확장 길이를 계산해 판단할 수 있다.

**영향**: copy area보다 큰 OOS 레코드를 클라이언트로 가져오는 모든 경로(카탈로그 행만이 아님)에서 page fetch가 불필요하게 늘어난다. `CBRD-28537` POC에서 히스토그램 100개를 로딩할 때 OOS는 `REC_BIGONE` 대비 page fetch가 34-76% 많았고, 그 대부분이 이 중복 읽기였다. 같은 크기의 `REC_BIGONE`은 첫 overflow 페이지에서 길이를 알 수 있어 이 비용이 없다. 따라서 이 결함은 OOS가 기존 heap overflow보다 느린 원인이 된다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

기준 리비전: `develop` `3d9a7b4ea8`. 측정과 POC는 `CBRD-28537`에서 수행했다.

### 현재 동작

1. 클라이언트 객체 fetch(`xlocator_fetch`)는 `locator_get_object`를 `COPY`, `HEAP_RECDES_CONSUME_RAW_BYTES`로 호출해 OOS 값을 copy area 안으로 확장한다 (`src/transaction/locator_sr.c:2476-2481`). 확장 결과가 copy area를 넘으면 필요한 크기를 음수 `recdes.length`로 담아 `S_DOESNT_FIT`을 반환하고, 호출자는 area를 키워 다시 요청한다(grow-and-retry).
2. 서버 측 확장 함수 `heap_record_replace_oos_oids` (`src/storage/heap_oos.cpp:629`)는 다음 순서로 동작한다.
   - `heap_oos_read_values` (`src/storage/heap_oos.cpp:421`) → `oos_read_many`: 레코드의 모든 OOS chunk를 읽는다.
   - `heap_oos_compute_layout` (`src/storage/heap_oos.cpp:469`): 확장 후 레코드 길이 `new_length`를 계산한다.
   - `heap_oos_build_record` (`src/storage/heap_oos.cpp:527-545`): 이 시점에야 `rec->area_size < state->new_length`를 비교하고, scan cache가 없거나 `keep_recdes_buffer`인 경우 `S_DOESNT_FIT`을 반환한다.
3. 따라서 첫 요청에서 읽은 chunk는 모두 버려지고, 재시도에서 같은 chain을 다시 읽는다.
4. inline OOS stub은 `[OOS OID | 전체 값 길이 | identity stamp]` 형식이며 `heap_oos_parse_inline_ref` (`src/storage/heap_oos.cpp:714`)가 전체 길이를 읽는다. 즉 chunk를 읽지 않고도 확장 후 길이를 계산할 수 있다.

### 확인 근거

- **gdb**: `dprintf heap_oos_build_record`로 히스토그램 fetch 한 번에 build가 2회 호출되는 것을 확인했다. 40,108B 레코드에 대해 area 16,332B → `S_DOESNT_FIT`, 이어서 area 49,100B → 성공. 히스토그램 20개를 읽으면 build가 40회 일어났다.
- **page fetch 측정**: 새 csql 세션에서 5개 테이블에 질의를 컴파일(최적화 레벨 2, 실행 없음)해 히스토그램 100개를 `db_get_histogram_for_optimizer`로 로딩했다. release 빌드, 3회 측정 중앙값이며 page fetch 수는 모든 측정에서 같았다. 아래 수치는 모든 변형에 공통인 클래스·통계 로딩을 포함한다.

| 페이지 크기 / 버킷 수 | `REC_BIGONE` (기준) | OOS (현재) | OOS (chunk 읽기 전 크기 판단, POC) |
|---|---|---|---|
| 16K / 1000 | 1105 | 1545 | 1005 |
| 4K / 300 | 993 | 1327 | 903 |
| 4K / 1000 | 1955 | 3437 | 1957 |

  POC 적용 전후 결과 데이터는 바이트 단위로 같았다. 값 하나는 300 버킷에서 8,328B, 1000 버킷에서 47,248B이다.
- **POC**: `CBRD-28537` POC 커밋 `e34d5d32b4`(미푸시)는 환경 변수로 켜는 실험 코드다. stub의 전체 길이로 payload와 확장 길이를 먼저 계산하고, area가 부족하면 `oos_read_many` 전에 `S_DOESNT_FIT`을 반환한다. 이 코드는 측정용이며 제품 수정안이 아니다.

### 범위

- 대상: 클라이언트 workspace로 OOS 레코드를 fetch하면서 확장 크기가 copy area(약 한 페이지)를 넘는 모든 경우. `_db_histogram`은 측정에 쓴 예시일 뿐이다.
- 대상 아님: 확장 크기가 copy area 안에 들어가는 레코드, scan cache가 area를 직접 늘리는 서버 내부 조회 경로(이 경로는 `S_DOESNT_FIT`을 반환하지 않는다).
- 별도 사안: OOS 트리거(약 4KB)와 페이지 크기 사이의 중간 크기 값은 이 결함과 무관하게 home 페이지와 chunk 페이지를 함께 읽어 `REC_HOME` 대비 page fetch가 늘어난다(POC 측정 16K/300에서 463 → 665). 이 이슈는 그 비용을 다루지 않는다.

## Acceptance Criteria

- copy area보다 큰 OOS 레코드를 클라이언트로 fetch할 때, area 부족으로 인한 재시도가 OOS chunk를 다시 읽지 않는다. 즉 레코드 하나의 chain은 성공한 확장에서 한 번만 읽힌다.
- area 부족 시 기존과 같이 `S_DOESNT_FIT`과 필요한 크기(음수 `recdes.length`)를 반환하며, 클라이언트의 grow-and-retry 동작은 바뀌지 않는다.
- 확장 결과는 현재와 바이트 단위로 같다. OOS chain 손상이나 길이 불일치를 검출하는 기존 검사는 약해지지 않는다.
- 위 측정과 같은 조건에서 copy area보다 큰 OOS 값의 로딩 page fetch가 `REC_BIGONE` 기준과 같거나 그보다 적다.

## Analysis Questions

- stub의 길이로 계산한 크기와 실제로 읽은 chunk 길이가 다를 때(손상, 동시 갱신 등) 어떻게 처리할지. 현재 읽은 뒤 검증하는 검사를 유지해야 한다.
- `xlocator_fetch_all`처럼 같은 확장 함수와 grow-and-retry를 쓰는 다른 COPY 경로도 같은 중복 읽기를 겪는지, 수정 후 함께 확인할지.

## Related Issues

- `CBRD-28537`: 이 결함을 발견하고 측정한 `_db_histogram` OOS POC.
- `CBRD-26818`, `CBRD-26815`: COPY 모드에서 확장 결과가 area를 넘으면 `S_DOESNT_FIT`을 반환하도록 한 변경과 그 회귀 수정. 이 이슈는 그 프로토콜을 유지하고, 판단 시점만 chunk 읽기 앞으로 옮기는 것을 다룬다.
- `CBRD-28064`: OOS 값 읽기의 값당 CPU 비용(메모리 복사 두 번 등). 같은 읽기 경로의 비용이지만, 이 이슈의 chain 재읽기와는 별개의 문제다.
