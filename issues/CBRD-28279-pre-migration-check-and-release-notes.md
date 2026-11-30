# [OOS] 이전 빌드 DB를 unloaddb·loaddb로 옮기기 전에 -1397로 거부될 행을 찾는 방법과 릴리스 노트 안내

**한 줄 요약**: OOS 병합([PR #7990](https://github.com/CUBRID/cubrid/pull/7990)) 이후 엔진은 이전 빌드가 만든 DB를 열지 않으므로 unloaddb·loaddb로 옮겨야 한다. 이때 이전 엔진에서는 정상이던 일부 행이 loaddb에서 -1397로 거부된다. 이 이슈는 그런 행을 unloaddb 전에 찾는 방법을 정하고, 릴리스 노트와 매뉴얼 안내를 준비한다. [CBRD-26357 리뷰 답글 4778790](https://jira.cubrid.org/browse/CBRD-26357?focusedCommentId=4778790#comment-4778790) 3절에서 약속한 후속 작업이다.

## Issue Triage

**이슈 수행 목적**: 운영자가 기존 DB를 새 엔진으로 옮기기 전에 loaddb에서 거부될 테이블과 행을 미리 찾고, 이관 전에 스키마나 데이터를 고칠 수 있게 한다. 릴리스 노트와 매뉴얼에서 거부되는 행의 모양, 확인 방법, 고치는 방법을 안내한다.

**이슈 수행 이유**: OOS 병합 이후 엔진은 이전 저장 형식의 DB를 시작 단계에서 -1401(`ER_BO_INCOMPATIBLE_STORAGE_FORMAT`)로 거부한다. 그래서 DB를 옮기는 방법은 unloaddb·loaddb뿐이다. 새 엔진은 사용자 테이블의 행이 한 페이지에 들어가지 않으면 -1397(`ER_HEAP_OOS_OVERPASS_MAXOBJ_SIZE`)로 거부한다. 이전 엔진은 이런 행을 여러 페이지에 걸친 레코드(`REC_BIGONE`)로 저장했다. 큰 가변 길이 값이 있는 행은 대부분 OOS로 값을 옮겨 한 페이지에 들어간다. 다만 아래 세 모양의 행은 값을 옮겨도 한 페이지를 넘는다. 그래서 이전 엔진에서 정상이던 행이 loaddb에서 실패한다.

- 큰 고정 길이 값(`BIT(n)` 등)이 있는 행
- 24바이트 이하의 작은 가변 값이나 OOS 참조(stub)가 수백 개 있는 행
- 한도보다 16바이트 이내로 작은 행

지금은 이런 행을 미리 찾는 도구나 문서가 없다.

**영향**: 대상은 이전 빌드로 만든 DB를 새 빌드로 옮기는 운영자와, 이관을 지원하는 기술 지원 담당자다. 거부 대상 행이 있으면 loaddb가 그 행에서 실패한다. 기본 옵션에서는 적재가 그 자리에서 멈춘다. `--error-control-file` 로 -1397을 무시하면 그 행이 빠진 채 적재가 끝난다. 코드를 읽어 보면 서버 쪽 loaddb는 무시한 행을 기록하지도, 실패 수에 세지도 않는다(아래 "loaddb에서 거부된 행은 어떻게 되는가"). 같은 거부로 loaddb 뒤 테이블이 비는 것은 다른 경로에서 재현됐다([CBRD-28051](https://jira.cubrid.org/browse/CBRD-28051)의 FORCE_INLINE 사례). 이전 빌드 DB의 거부 대상 행으로 이관을 직접 재현하지는 않았다. 실제 고객 DB에 이런 행이 얼마나 있는지는 알 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 거부 정책 자체는 바꾸지 않는다.

---

## AI-Generated Context

## Description

근거 소스는 `develop` `3d9a7b4ea8` 이다. 아래 `파일:줄` 은 모두 이 커밋 기준이다. 페이지 크기는 기본값 16KB로 가정한다.

### 용어

- **OOS(Out-of-row Overflow Storage)**: 행이 커지면 큰 가변 길이 값을 테이블 힙 밖의 별도 OOS 파일로 옮기는 저장 방식이다. PR #7990으로 `develop` 에 들어왔다(`68a9c7766f`, 2026-11-20).
- **OOS stub**: 값을 OOS로 옮긴 자리에 행 안에 남는 24바이트 참조다. OOS 위치 OID 8바이트, 값 전체 길이 8바이트, 식별 스탬프 8바이트로 이루어진다(`OR_OOS_INLINE_SIZE`, `src/base/object_representation.h:527-528`; `src/storage/oos_file.hpp:129-130`).
- **OOS 대상 값**: 행 안 크기가 24바이트보다 큰 가변 길이 값이다(`src/storage/heap_file.c:14463-14466`). 24바이트 이하 값은 옮겨도 stub 크기와 같거나 커지므로 옮기지 않는다. 고정 길이 컬럼과 `STORAGE FORCE_INLINE` 컬럼도 옮기지 않는다.
- **OOS 목표 크기**: OOS 이동을 시작하고 멈추는 기준 크기다. 한 페이지에 행 네 개가 들어가는 크기로, 16KB 페이지에서 4,060바이트다(`heap_oos_inline_target_size`, `src/storage/heap_file.c:14258`, `:14267`). 행이 이 크기를 넘으면 큰 값부터 하나씩 옮기고, 이 크기 이하가 되면 멈춘다.
- **최대 레코드 크기**: 행 하나가 한 페이지에 들어갈 수 있는 최대 크기다(`heap_Maxslotted_reclength`, `src/storage/heap_file.c:3972-3974`). 16KB 페이지에서 16,236바이트다.
- **`REC_BIGONE`**: 최대 레코드 크기를 넘는 행을 여러 overflow 페이지에 나눠 저장하는 레코드 형식이다. 이전 엔진은 큰 사용자 행을 모두 이 형식으로 저장했다.
- **inline 하한**: OOS로 옮길 수 있는 값을 모두 옮긴 뒤에도 행 안에 남는 크기다. 이 이슈에서 거부 여부를 정하는 값이다. 정확한 식은 아래 "정확한 거부 조건"에 있다.
- **MVCC 헤더 여유분(header slack)**: 사용자 테이블 행의 헤더는 INSERT 직후 16바이트다. 나중에 UPDATE나 DELETE를 하면 이전 버전 위치와 삭제 트랜잭션 ID가 붙어 최대 32바이트로 커진다(`OR_MVCC_INSERT_HEADER_SIZE`, `OR_MVCC_MAX_HEADER_SIZE`, `src/base/object_representation_constants.h:142`, `:148`). 새 엔진은 거부 여부를 판단할 때 처음부터 32바이트로 계산한다. 차이인 16바이트가 여유분이다.

### 왜 unloaddb·loaddb로만 옮길 수 있는가

PR #7990은 디스크 호환성 버전(11.5)을 그대로 두고 저장 형식만 바꿨다. 대신 DB를 만들 때 첫 볼륨 헤더에 저장 형식 번호(`DISK_STORAGE_FORMAT_REVISION` = 1, `src/storage/disk_manager.h:42`)를 기록한다. PR #7990 이전 빌드가 만든 볼륨은 이 칸이 예약 영역이라 0이다(`src/storage/disk_manager.c:98-99`). 서버는 시작할 때 다른 페이지를 읽기 전에 이 번호를 비교한다(`disk_check_storage_format`, `src/storage/disk_manager.c:6029`, 비교와 오류는 `:6048-6052`; 호출은 `src/transaction/boot_sr.c:2321`, `:5570`). 번호가 다르면 -1401(`ER_BO_INCOMPATIBLE_STORAGE_FORMAT`, `src/base/error_code.h:1812`)로 거부한다. 메시지는 다음과 같다(`msg/en_US.utf8/cubrid.msg:1525`).

> The database was created by a CUBRID build with an incompatible storage format (format %1$d, this build %2$d). Unload it with the build that created it, then load it into a database created by this build.

따라서 이전 `develop` 빌드를 포함해 PR #7990 이전 빌드로 만든 DB는 그 빌드로 unloaddb한 뒤 새 빌드로 만든 DB에 loaddb해야 한다. loaddb는 모든 행을 새 엔진의 규칙으로 다시 배치하므로, 아래 거부 조건이 모든 행에 적용된다.

### 대부분의 큰 행은 문제없이 옮겨진다

이전 엔진에서 `REC_BIGONE` 이던 행은 대부분 큰 가변 길이 값(`VARCHAR`, `CHAR`, `BIT VARYING`, LOB 위치 정보 등) 때문에 컸다. 새 엔진은 이런 값을 큰 것부터 OOS로 옮긴다. 행이 4,060바이트 이하가 되면 멈추므로 결과 행은 한 페이지에 충분히 들어간다. 이런 행은 loaddb에서 문제없이 실린다.

`CHAR(n)` 은 거부 원인이 아니다. 11.4 이하 릴리스에서는 `CHAR` 가 고정 길이였지만, 지금 엔진에서는 가변 길이 타입이다(`tp_Char` 의 가변 플래그가 1, `src/object/object_primitive.c:12615-12616`; CBRD-26663). 그래서 큰 `CHAR` 값도 다른 가변 값처럼 OOS로 옮겨진다. 고정 길이로 남는 큰 타입은 사실상 `BIT(n)` 이다(`tp_Bit` 의 가변 플래그가 0, `:13340-13341`).

### 거부되는 세 가지 행 모양

세 경우 모두 OOS로 옮길 수 있는 값이 없거나, 모두 옮겨도 inline 하한이 최대 레코드 크기를 넘는다. 이전 엔진은 (a)와 (b)를 `REC_BIGONE` 으로, (c)를 보통 레코드로 저장했다.

**(a) 큰 고정 길이 컬럼.** 고정 길이 컬럼은 OOS로 옮길 수 없고, 값이 NULL이어도 행 안에서 선언 크기만큼 자리를 차지한다. 그래서 테이블 정의만으로 inline 하한이 정해진다.

```sql
-- image 는 17,000바이트 고정 길이. 행 크기 32 + 4 + (4 + 17000) = 17,040 > 16,236
create table t_fixed (id int, image bit(136000));
insert into t_fixed values (1, B'1');     -- -1397
insert into t_fixed (id) values (2);      -- -1397 (image 가 NULL이어도 같은 크기)
```

`BIGINT` 컬럼 2,100개(32 + 264 + 16,800 = 17,096바이트)처럼 작은 고정 길이 컬럼이 아주 많은 테이블도 같다. 위 두 크기는 [CBRD-28051](https://jira.cubrid.org/browse/CBRD-28051)이 PR #8416 head(`89496263e`)에서 측정한 값과 같다. 그때 오류 코드는 -1396이었고, develop 병합 과정에서 -1397로 바뀌었다. 측정은 새 엔진에서 바로 INSERT해서 했고, 이전 빌드 DB를 이관해서 하지는 않았다.

**(b) 24바이트 이하 가변 값, 또는 OOS stub이 수백 개인 행.** 가변 값 하나는 작아도 개수가 많으면 행이 한 페이지를 넘는다. 24바이트 이하 값은 OOS 대상이 아니고, 큰 값을 옮겨도 그 자리에 24바이트 stub이 남는다.

- 길이 22바이트 이하인 `VARCHAR` 값은 행 안에서 24바이트 이하를 차지한다. 길이 1바이트, 본문, 종료 문자 1바이트를 4바이트 단위로 올림한 크기다(`or_varchar_length_internal`, `src/base/object_representation.h:2416-2445`). 예를 들어 20자 값 하나는 24바이트이고, OOS로 옮기지 않는다.
- `VARCHAR(20)` 컬럼 700개를 모두 20자 값으로 채운 행: 32 + 오프셋 표 1,404 + 700 × 24 = 18,236바이트로 거부된다. 같은 모양에서 컬럼이 623개면 16,232바이트로 받아들여지고, 624개면 16,260바이트로 거부된다.
- `VARCHAR(100)` 컬럼 700개를 모두 100자 값으로 채운 행: 값은 하나에 104바이트라 모두 OOS로 옮겨진다. 그래도 stub 700개(700 × 24)가 남아 같은 18,236바이트로 거부된다.

이 항목의 크기는 아래 식으로 계산한 값이며, 실행해서 확인하지는 않았다.

**(c) MVCC 헤더 여유분 경계의 행.** 새 엔진은 행 헤더를 처음부터 최대 32바이트로 계산한다(`src/storage/heap_file.c:15586`). 이렇게 하면 나중에 UPDATE나 DELETE로 헤더가 커져도, 받아들인 행이 `REC_BIGONE` 이 되지 않는다. 대신 INSERT 직후 크기(헤더 16바이트)로는 한 페이지에 들어가는 행도, 한도보다 16바이트 이내로 작으면 거부된다. 16KB 페이지에서 헤더 16바이트 기준 크기가 16,221~16,236바이트인 행이다.

```sql
-- 헤더 16바이트 기준 16 + 4 + 4 + 16200 = 16,224 (이전 엔진에서는 보통 레코드)
-- 새 엔진 계산 32 + 4 + 4 + 16200 = 16,240 > 16,236 -> -1397
create table t_slack (id int, b bit(129600));
insert into t_slack values (1, B'1');
-- 4바이트 작은 bit(129568) 이면 32 + 4 + 4 + 16196 = 16,236 으로 받아들여진다(계산값)
```

`bit(129600)` 의 16,240바이트 거부는 CBRD-28051이 측정한 값이다. (c)는 (a)나 (b)와 겹칠 수 있다. 다만 이전 엔진에서 `REC_BIGONE` 이 아니었기 때문에, overflow 레코드 수만 보는 검사로는 찾을 수 없다.

### 정확한 거부 조건

판정은 쓰기 시점에 행을 배치하는 `heap_attrinfo_transform_to_disk_internal` (`src/storage/heap_file.c:15524`)에서 한다. OOS 이동 계획(`heap_attrinfo_determine_disk_layout`, `:14368`)이 끝난 직후, OOS 값을 하나도 쓰기 전이다(`:15589-15598`).

```c
if (unlikely (heap_is_big_length ((int) inline_size_after_oos)
              && (has_oos || !oid_is_system_class (&attr_info->class_oid))))
  {
    er_set (ER_ERROR_SEVERITY, ARG_FILE_LINE, ER_HEAP_OOS_OVERPASS_MAXOBJ_SIZE, 2, (int) inline_size_after_oos,
            heap_Maxslotted_reclength);
    return S_ERROR;
  }
```

`heap_is_big_length` 는 `length > heap_Maxslotted_reclength` 이다(`:1129-1132`). 사용자 테이블은 시스템 클래스가 아니므로, OOS 값이 없어도 크기만으로 거부된다. 시스템 카탈로그 행은 지금도 `REC_BIGONE` 을 쓸 수 있다. 오류는 -1397(`src/base/error_code.h:1804`)이고 메시지는 다음과 같다(`msg/en_US.utf8/cubrid.msg:1517`).

> The record cannot be stored because its size (%1$d bytes) exceeds the maximum record size (%2$d bytes) after moving eligible variable-length columns to out-of-row storage (OOS). A record must fit in one page. Reduce the size of fixed-length, small variable-length, or STORAGE FORCE_INLINE columns.

사용자 테이블(MVCC 테이블) 행의 판정 크기 R은 다음과 같다.

```text
R = 32                     전체 MVCC 헤더 (INSERT 헤더 16 + 여유분 16)
  + VOT                    가변 컬럼 오프셋 표: 가변 컬럼이 없으면 0,
                           있으면 4의 배수로 올림한 w × (가변 컬럼 수 + 1)
                           w 는 헤더 16바이트 기준 행 크기가 127 이하면 1, 32767 이하면 2, 그 밖은 4
  + BB                     고정 길이 컬럼의 NULL 비트맵: ceil(고정 컬럼 수 / 32) × 4
  + F                      고정 길이 컬럼 크기의 합 (tp_domain_disk_size, NULL이어도 포함)
  + Σ V                    가변 값의 행 안 크기: NULL은 0, OOS로 옮긴 값은 24, 나머지는 값의 디스크 크기
```

근거는 `heap_attrinfo_get_record_header_size` (`src/storage/heap_file.c:14231`), 고정 길이 크기 `:14399`, OOS 이동 루프 `:14453-14505`, 여유분 가산 `:15586` 이다.

OOS 이동은 R이 목표 크기 T(4,060바이트) 이하가 되면 멈춘다. T는 최대 레코드 크기 M(16,236바이트)보다 작다. 그래서 이동이 중간에 멈춘 행은 거부되지 않는다. 거부되는 행은 옮길 수 있는 값을 모두 옮긴 행뿐이다. 결국 거부 조건은 다음과 같다.

- **inline 하한** R_min = 위 식에서 OOS 대상 값(가변, 24바이트 초과, `FORCE_INLINE` 아님)을 모두 24로 바꾼 크기
- **R_min > M 이면 거부, R_min = M 이면 받아들인다.**

M과 T는 페이지 크기로 정해지는 서버 값이다.

- M = 4바이트 단위 내림(DB 페이지 크기 − 페이지 헤더 32 − 슬롯 4 − 힙 체인 40 − 여유 32)
- DB 페이지 크기 = IO 페이지 크기 − 40
- 16KB 페이지에서 M = 16,236이다(측정값). 4KB와 8KB 페이지에서는 각각 3,948과 8,044다(계산값).
- 클라이언트는 기존 API `heap_get_maxslotted_reclength` (`src/communication/network_interface_cl.h:140`)로 M을 받을 수 있다.

loaddb는 SA 모드와 CS 모드 모두 이 판정을 거친다.

- CS 모드: 서버 쪽 loaddb가 줄마다 `heap_attrinfo_prepare_record` 로 행을 배치한다(`src/loaddb/load_server_loader.cpp:899`).
- SA 모드: 클라이언트가 보낸 레코드가 OOS 목표 크기에 가까우면, 서버 계층이 같은 함수로 다시 배치한다. 비교 기준은 T − 32이고 헤더 여유분을 미리 뺀다(`locator_finalize_oos_record`, `src/transaction/locator_sr.c:6755`; `heap_oos_needs_record_preparation`, `src/storage/heap_oos.cpp:119`, `:127-131`).

### loaddb에서 거부된 행은 어떻게 되는가

아래는 코드를 읽어서 파악한 동작이며, 직접 실행하지는 않았다.

- **CS 모드, 기본 옵션**:
  - 줄 끝(`server_object_loader::finish_line`, `src/loaddb/load_server_loader.cpp:884`)에서 -1397이 나면 `error_handler::on_failure` (`src/loaddb/load_error_handler.cpp:76-83`)가 줄 번호와 메시지를 기록하고 세션을 실패시킨다(`:133-137`).
  - 그러면 적재가 멈춘다. 이미 주기적으로 커밋한 행(기본 10,240행마다, `src/loaddb/load_common.hpp:118`)이 남는지는 확인하지 않았다.
- **CS 모드, `--error-control-file` 에 -1397을 적은 경우**:
  - `is_last_error_filtered` (`src/loaddb/load_error_handler.cpp:174-189`)가 오류를 지우고, 그 행만 버린 뒤 다음 줄로 넘어간다(`src/loaddb/load_server_loader.cpp:929-934`).
  - 이때 실패 수를 세는 `session::on_error` (`src/loaddb/load_session.cpp:395-404`)를 부르지 않는다. 그래서 버린 행은 로그에도, 실패 수에도 나오지 않는다.
- **SA 모드**:
  - 행을 줄마다 쓰지 않고, flush 주기나 커밋 때 모아서 서버 계층으로 보낸다(`src/loaddb/load_sa_loader.cpp:1227-1247`). 그래서 -1397은 묶음 단위로 드러난다.
  - 무시하지 않은 오류는 `ldr_abort` 로 트랜잭션을 되돌린다(`:1290`, `:7081-7094`). 무시한 오류는 작업 공간의 인스턴스를 모두 버린다(`ws_decache_all_instances`, `:1244`).
  - 묶음 전체가 빠지는지 그 행만 빠지는지는 확인하지 않았다.
- **관찰된 사례**:
  - CBRD-28051은 SA 모드 loaddb에서 -1397 행이 있는 테이블을 실었다. 결과는 종료 코드 3이었고, 한 페이지에 들어가는 다른 행까지 포함해 테이블이 0행이었다.
  - 그 사례는 `STORAGE FORCE_INLINE` 컬럼을 쓴 새 엔진 DB였다. 이전 빌드 DB에는 이 옵션이 없으므로, 이 이슈의 세 모양과는 원인이 다르다.

### 이미 있는 것

- PR #7990 본문의 "릴리스 노트(넓은 행 호환성 변경)" 항목이 거부 대상을 이렇게 설명한다.
  - 큰 가변 값을 OOS로 옮긴 뒤에도 16,236바이트를 넘는 행은 -1397로 실패한다.
  - 이전 버전에서 unloaddb한 데이터에 이런 행이 있으면 loaddb에서 그 행이 실패할 수 있다.
  - 고정 길이 컬럼, `STORAGE FORCE_INLINE`, 작은 가변 값이 많은 행도 같다.

  사전 검사 방법, 헤더 여유분 경계, 고치는 방법, loaddb가 실패한 뒤의 상태는 다루지 않는다.
- 이전 엔진에도 있는 `SHOW HEAP CAPACITY OF <테이블>` 은 다음 값을 보여 준다(`src/parser/show_meta.c:337-360`).
  - 테이블별 `REC_BIGONE` 행 수(`Num_overflowed_recs`, 집계는 `src/storage/heap_file.c:10206-10208`)
  - 고정·가변 컬럼 수
  - 고정 길이 컬럼 크기의 합(`Total_size_fixed_width_attrs`)

  다만 overflow 행 수에는 OOS로 문제없이 옮겨질 행도 들어 있고, (c) 경계 행은 빠져 있다. 그래서 이 값만으로는 거부 대상을 정확히 가릴 수 없다.

### CBRD-28051과의 관계

[CBRD-28051](https://jira.cubrid.org/browse/CBRD-28051)과 이 이슈는 같은 -1397 거부 규칙에서 나온 서로 다른 문제다. 둘 다 거부 규칙 자체는 바꾸지 않는다.

| | CBRD-28051 | CBRD-28279 (이 이슈) |
|---|---|---|
| 시점 | 새 엔진에서 `CREATE TABLE`, `ALTER` 를 실행할 때 | 이전 빌드 DB를 unloaddb하기 전 |
| 대상 | 고정 길이 부분만으로 한도를 넘는 스키마, 큰 FORCE_INLINE 값이 있는 테이블의 `ADD COLUMN` | 이전 엔진에 이미 저장된 행 중 새 엔진이 거부할 행 |
| 결과물 | DDL 시점 거부(엔진 수정) | 사전 검사 방법, 릴리스 노트와 매뉴얼 안내 |

CBRD-28051이 반영되면 (a) 모양 테이블은 loaddb의 스키마 단계(`CREATE TABLE`)부터 실패하게 된다. 이것이 loaddb 전체 흐름과 안내 문구에 어떤 영향을 주는지는 아래 ANALYSIS 항목에 넣었다.

### 거부 정책을 유지하는 근거

OOS 명세 §1 "bigone Rejection"이 2026-11-09에 다음 두 가지를 확정했다.

- 비시스템 클래스 행이 `REC_BIGONE` 을 필요로 하면 거부한다.
- 헤더 여유분 안에 드는 행도 거부한다("rejected even though they would fit today").

인치준 님 OOS 리뷰([CBRD-26357 댓글 4778787](https://jira.cubrid.org/browse/CBRD-26357?focusedCommentId=4778787#comment-4778787))는 이 거부 대신 이전처럼 `REC_BIGONE` 으로 저장하는 방식을 권고했다. 답글 4778790은 다음 이유로 이 권고에 동의하지 않았다.

- 명세가 이미 결정한 사항이다.
- `REC_BIGONE` 과 OOS가 섞이면 헤더 크기와 오프셋 폭을 다시 계산해야 하는 위험이 있다.

대신 답글은 이관 시 거부되는 행이 생긴다는 점을 인정하고 이 이슈를 후속으로 두었다. 이 이슈도 거부 조건을 바꾸지 않는다.

### 이 이슈의 결과물

1. **사전 검사 방법**: 운영자가 이전 빌드의 DB에서 unloaddb 전에 실행할 수 있어야 한다. 결과는 위 세 모양을 모두 찾고, 테이블과 행을 식별할 수 있어야 한다.
2. **판정 규칙 문서**: 위 R_min 식, M과 T 값, 경계 동작을 운영자가 이해할 수 있게 정리한다. 경계 동작은 R_min = M이면 받아들이고 M + 1이면 거부하는 것과, 헤더 여유분 16바이트를 말한다. 이전 엔진에서 얻을 수 있는 정보로 R_min을 다시 계산할 수 있는지, 오차가 있으면 어느 방향인지도 적는다.
3. **릴리스 노트와 매뉴얼 안내**: 다음 내용을 담는다. 고치는 방법 후보는 ANALYSIS에서 효과를 확인한다.
   - 거부되는 행의 예와 사전 검사 방법
   - loaddb가 -1397을 만났을 때의 동작과 `--error-control-file` 사용 시 주의점
   - 고치는 방법. 예: 큰 `BIT(n)` 을 `BIT VARYING(n)` 으로 바꿔 OOS 대상으로 만들기, 컬럼이 많은 테이블을 나누기, 작은 컬럼 여러 개를 큰 컬럼 하나로 합치기, 경계 행을 16바이트 이상 줄이기

### 관련 이슈

- 상위: [CBRD-26978](https://jira.cubrid.org/browse/CBRD-26978)
- [CBRD-26357](https://jira.cubrid.org/browse/CBRD-26357): OOS 에픽. 리뷰([댓글 4778787](https://jira.cubrid.org/browse/CBRD-26357?focusedCommentId=4778787#comment-4778787))와 답글([4778790](https://jira.cubrid.org/browse/CBRD-26357?focusedCommentId=4778790#comment-4778790))
- [CBRD-28051](https://jira.cubrid.org/browse/CBRD-28051): DDL 시점 거부
- CBRD-26937, CBRD-27259: 쓰기 시점 거부 규칙과 그 범위를 OOS 값이 없는 사용자 행까지 넓힌 이슈

## Acceptance Criteria

- 운영자가 이전 빌드의 DB에서 unloaddb 전에 실행할 수 있는 사전 검사 방법이 문서나 도구로 제공된다.
- 사전 검사가 세 모양을 모두 거부 대상으로 찾는다. 대상은 큰 고정 길이 행, 24바이트 이하 가변 값이나 OOS stub이 수백 개인 행, 헤더 여유분 경계 행이다.
- 사전 검사가 OOS로 옮겨질 보통의 큰 행을 거부 대상으로 보고하지 않는다. 판정이 근사라면 오차의 방향과 크기가 문서에 적혀 있다.
- 경계에서 새 엔진 판정과 일치한다. R_min = M인 행은 통과로, M + 1인 행은 거부 대상으로 판정한다.
- 릴리스 노트와 매뉴얼 문구가 확정된다. 문구에는 거부되는 행의 예, 사전 검사 방법, loaddb 동작과 `--error-control-file` 주의점, 고치는 방법이 들어간다.
- -1397 거부 조건(`src/storage/heap_file.c:15589-15598`)은 바뀌지 않는다.

### ANALYSIS에서 확인할 것

- **loaddb 실패 범위.** CS 모드와 SA 모드 각각에서, 기본 옵션으로 -1397을 만났을 때 남는 행을 실행으로 확인한다. 이미 커밋한 묶음이 남는지, 현재 묶음만 되돌리는지, 테이블 전체가 비는지 본다. CBRD-28051 사례에서 한 페이지에 들어가는 행까지 빠진 이유도 확인한다.
- **`--error-control-file` 동작.** -1397을 적었을 때 CS 모드에서 그 행만 빠지는지, 버린 행이 정말 로그와 실패 수에 남지 않는지 확인한다. SA 모드에서 그 행만 빠지는지, flush 묶음 전체가 빠지는지도 확인한다. 조용히 빠지는 것이 맞다면 안내 문구로 충분한지, 별도 이슈로 고칠지 정한다.
- **SQL만으로 검사할 수 있는가.** 이전 엔진에서 SQL만으로 R_min을 계산할 수 있는지 확인한다. 쓸 수 있는 정보는 카탈로그(`db_attribute`), `SHOW HEAP CAPACITY`, 값별 `DISK_SIZE()` 다. 차이가 생길 수 있는 곳은 두 가지다. 11.4 이하에서 고정 길이였던 `CHAR` 와, 255바이트 이상 문자열의 압축 여부가 이전 엔진과 새 엔진에서 다를 수 있다. 이런 차이 때문에 경계 몇 바이트에서 판정이 달라질 수 있는지 확인한다.
- **도구가 필요한가.** SQL로 정확히 계산할 수 없으면 대안을 비교한다. 하나는 새 엔진의 판정 규칙으로 unload 파일을 검사하는 도구다. 예를 들어 지금 행을 넣지 않는 loaddb `--data-file-check-only` 에 크기 판정을 더할 수 있다. 다른 하나는 시험 DB에 먼저 loaddb해 거부 행을 모으는 절차다. 비용과 정확도를 비교한다.
- **CBRD-28051과 순서.** CBRD-28051이 반영되면 (a) 모양 테이블은 스키마 단계에서 실패한다. 그 뒤 데이터 단계에서 그 테이블 행이 어떻게 보고되는지, 안내 문구를 어떻게 나눌지 정한다.
- **페이지 크기별 값.** 4KB와 8KB 페이지의 M과 T를 실제 DB에서 확인해 문서에 적는다.
