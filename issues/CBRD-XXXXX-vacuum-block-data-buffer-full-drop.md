# [VACUUM] vacuum block 데이터 버퍼가 가득 차면 release 빌드에서 log block 정보를 조용히 버린다

**한 줄 요약**: 엔진 구조 감사(develop `dd84074ab8`) 중 발견한 잠재 결함으로, 로그 append 경로가 vacuum block 정보를 버퍼에 넣지 못하면 release 빌드에서 그 block의 vacuum 작업이 영구히 사라지는 문제를 다룬다.

## Issue Triage

**이슈 수행 목적**: vacuum이 처리해야 할 log block 정보가 버퍼 사정 때문에 사라지지 않게 하고, 그런 상황이 생기면 운영자가 알 수 있게 한다.

**이슈 수행 이유**: `vacuum_produce_log_block_data`는 로그 헤더의 block 정보를 먼저 초기화한 뒤 버퍼에 넣는다. 넣기에 실패하면 release 빌드에서는 오류 로그만 남기고 반환하므로 그 block 정보를 다시 만들 방법이 없다. 코드의 TODO 주석도 이 유실을 인정한다.

**영향**: 유실된 block에 속한 heap과 B-tree의 삭제된 버전 및 insert MVCCID 정리가 이루어지지 않아, 공간이 회수되지 않고 인덱스에 불필요한 엔트리가 남는다. 버퍼 용량은 1024 block이고 기본 block 크기는 31 로그 페이지이므로, vacuum master가 약 3만 개 로그 페이지 분량을 소비하지 못하는 동안에만 일어난다. 정적 코드 확인 결과이며, 현장 발생 여부와 빈도는 확인되지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

로그 append 경로는 `prior_lsa_mutex` 안에서 log block 경계를 넘을 때 `vacuum_produce_log_block_data`를 부른다([log_append.cpp:1430-1438](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/transaction/log_append.cpp#L1430-L1438)). 이 함수는 다음 순서로 동작한다([vacuum.c:3333-3362](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/query/vacuum.c#L3333-L3362)).

1. 로그 헤더의 block 정보로 `block_data`를 만든다.
2. 다음 block을 위해 `log_Gl.hdr.does_block_need_vacuum`과 `newest_block_mvccid`를 초기화한다.
3. `vacuum_Block_data_buffer->produce (block_data)`가 실패하면 오류 로그를 남기고 `assert (false); return;`한다.

```c
  if (!vacuum_Block_data_buffer->produce (block_data))
    {
      /* Push failed, the buffer must be full */
      /* TODO: Set a new message error for full block data buffer */
      /* TODO: Probably this case should be avoided... Make sure that we do not lose vacuum data so there has to be
       * enough space to keep it. */
      vacuum_er_log_error (VACUUM_ER_LOG_ERROR, "%s", "Cannot produce new log block data! The buffer is already full.");
      assert (false);
      return;
    }
```

버퍼 용량은 `VACUUM_BLOCK_DATA_BUFFER_CAPACITY 1024`이다([vacuum.c:477](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/query/vacuum.c#L477)). 이 버퍼는 vacuum master만 비운다. 따라서 master가 멈추거나 늦어지면 버퍼가 찬다. master가 늦어질 수 있는 예로는 vacuum data 페이지 I/O나 horizon 계산 대기가 있다.

### 영향 범위

- 같은 코드가 `release/10.2`부터 `release/11.4`까지의 브랜치에 있다(소스 비교만 했고 실행 검증은 없다).
- 메시지 문자열 이력은 2016-01-21 커밋 `8cea8faa99`까지 거슬러 올라간다.
- 재시작 시 `vacuum_recover_lost_block_data`가 마지막으로 저장된 block 뒤를 복구한다. 중간에 빠진 block까지 복구하는지는 확인하지 않았다.

### Expected Result

버퍼가 가득 차도 block 정보가 사라지지 않는다. 예를 들어 다음 block에 합치거나, producer가 기다리거나, 재시작 복구가 그 범위를 다시 만든다. 이런 상황은 서버 수준 오류나 통계로 드러난다.

### Actual Result (정적 분석)

release 빌드에서 해당 block 정보가 사라지고, vacuum 전용 로그에만 기록된다.

### ANALYSIS 확인 사항

- 현장 로그에 "Cannot produce new log block data! The buffer is already full." 메시지가 나온 적이 있는가.
- `vacuum_recover_lost_block_data`([vacuum.c:6345](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/query/vacuum.c#L6345))가 중간의 빈 구간을 복구하는가.
- 로그 append 임계 구역 안에서 기다리게 하는 방식과 block을 합치는 방식 중 무엇이 안전한가.

## 관련 이슈

- [CBRD-28781](https://jira.cubrid.org/browse/CBRD-28781) (Develop): 셧다운 때 vacuum master가 버퍼를 해제한 뒤 dblink 2PC 데몬이 로그를 쓰면 `vacuum_produce_log_block_data`가 버퍼를 찾지 못해 release에서 block을 잃는다. 같은 함수, 같은 결과(헤더 초기화 뒤 반환)지만 원인은 버퍼 해제 후 접근이고, 이 이슈는 버퍼가 살아 있으나 가득 찬 경우다.
- [CBRD-28286](https://jira.cubrid.org/browse/CBRD-28286) (Resolved, Fixed in guava): 셧다운 중 checkpoint가 같은 함수의 assert에 걸린 core. 원인은 셧다운 경합이다.
- 세 이슈 모두 "로그 헤더의 block 표시를 먼저 지우고, 버퍼에 넣지 못하면 그냥 반환한다"는 같은 구조를 공유한다. ANALYSIS에서 함께 다룰지 triage가 판단한다.

### 분류 제안

- JIRA 유형: Correct Error (Reliability / data integrity, 잠재)
- Component: vacuum
- Affects Version/s: `10.2`와 Affects Later Versions 체크를 제안한다. 근거는 유지보수 브랜치의 동일 소스이며 실행 검증은 없다.
