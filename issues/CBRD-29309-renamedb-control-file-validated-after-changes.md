# [Bug][renamedb] 제어 파일(-i) 항목이 잘못되면 로그와 일부 볼륨의 이름을 바꾼 뒤에 실패해 DB가 중간 상태로 남는다

**한 줄 요약**: [PR #9437](https://github.com/CUBRID/cubrid/pull/9437)(CBRD-28851) 리뷰의 E-03에 대응하는 후속 이슈로, `cubrid renamedb -i` 가 제어 파일의 항목을 DB를 바꾸기 전에 모두 검사하지 않아, 잘못된 항목이 있으면 이름이 반쯤 바뀐 DB를 남기는 문제를 다룬다.

## Issue Triage

**이슈 수행 목적**: 제어 파일에 빠지거나 잘못된 항목이 있으면 `renamedb` 가 DB 파일을 하나도 바꾸지 않고 오류로 끝나, DB를 옛 이름으로 그대로 쓸 수 있게 한다.

**이슈 수행 이유**: `renamedb` 는 로그 아카이브를 지우고 활성 로그의 이름을 바꾼 뒤에 제어 파일의 볼륨 항목을 한 줄씩 읽으면서 볼륨 이름을 바꾼다. 볼륨 1의 항목이 없으면 볼륨 0의 이름이 이미 바뀐 상태에서 오류가 난다. PR #9437 리뷰에서 볼륨이 2개인 DB로 재현했고, PR 작성자가 PR의 범위에서 분리하기로 했다.

**영향**: `renamedb -i` 를 쓰는 DBA가 제어 파일을 잘못 작성하면, 파일을 옛 이름으로 직접 되돌려야 DB를 다시 쓸 수 있다. PR #9437이 병합되면 되돌린 뒤 볼륨 정보 파일(`_vinf`)도 직접 만들어야 한다. 재현에서 데이터 손실은 없었다. `-i` 를 쓰지 않는 `renamedb` 에는 해당하지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. DB를 바꾸기 전에 제어 파일 전체를 검사하는 방법을 후보로 검토한다.

---

## Description

`cubrid renamedb` 의 `-i` 옵션은 볼륨마다 `볼륨번호 옛경로 새경로` 를 적은 파일을 받아 볼륨을 원하는 위치와 이름으로 옮긴다. develop `5d86d4e3a3` 의 [`logpb_rename_all_volumes_files ()`](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/transaction/log_page_buffer.c#L10816)는 다음 순서로 동작한다.

1. [로그 아카이브를 지운다](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/transaction/log_page_buffer.c#L10942-L10956).
2. [활성 로그의 이름을 바꾸고](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/transaction/log_page_buffer.c#L10958), 옛 볼륨 정보 파일을 지운 뒤 새로 만든다.
3. [볼륨을 하나씩 돌며](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/transaction/log_page_buffer.c#L11070-L11095) 제어 파일의 항목을 읽고, 볼륨 헤더와 파일의 이름을 바꾼다.

항목이 부족하거나 순서, 경로가 맞지 않는 오류는 3번에서 해당 볼륨 차례가 되어야 드러난다. 그 앞의 변경은 되돌리지 않는다. 볼륨 0의 항목이 잘못된 경우에도 1번과 2번은 이미 끝난 뒤이다. 이 순서는 소스에서 확인했고, 아래 재현은 볼륨 1의 항목이 없는 경우이다.

미리 검사하는 코드는 [`-E`(확장 볼륨 경로)를 준 경우](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/transaction/log_page_buffer.c#L10855-L10910)에만 있다. 이 코드는 1번 전에 모든 볼륨의 경로를 확인한다.

## Test Build

PR #9437 리뷰에서 base `286f64cb23`(debug)과 PR head `111f5321f8`(debug, release)로 확인했다. 11.4 이하 버전에서는 확인하지 않았다.

## Repro

1. 볼륨이 2개인 DB `j1` 을 만들고 정지한다.
2. 볼륨 0의 항목만 적은 제어 파일 `ctl` 을 만든다.

   ```text
   0 /path/to/j1 /path/to/j2
   ```

3. `cubrid renamedb -i ctl j1 j2` 를 실행한다.

## Expected Result

제어 파일 오류를 알리고 끝나며, DB 파일은 하나도 바뀌지 않는다. `cubrid checkdb -S j1` 이 바로 성공한다.

## Actual Result

```text
File "ctl" does not have enough entries: 2 entries expected.
```

이때 볼륨 0과 로그 파일은 이미 새 이름이다. 볼륨 0, 로그 파일, 키 파일을 옛 이름으로 직접 되돌린 뒤의 결과는 다음과 같다.

| 되돌린 뒤 확인한 것 | base `286f64cb23` | PR #9437 head `111f5321f8` |
| --- | --- | --- |
| 볼륨 0 헤더의 이름 | `j1` (트랜잭션 취소로 복원됨) | `j2` |
| `cubrid checkdb -S j1` | 성공 | 실패: `Unable to interpret ".../j1" as a database.` |
| `j1_vinf` 를 직접 만든 뒤 `checkdb` | 성공, 200행 모두 있음 | 성공, 200행 모두 있음 |

두 빌드 모두 DB가 중간 상태로 남는다. PR #9437은 볼륨 헤더 변경을 로깅하지 않으므로 되돌리는 데 필요한 작업이 하나 더 늘어난다.

## Additional Information

ANALYSIS에서 확인할 점은 다음과 같다.

- 항목을 읽는 [`logpb_next_where_path ()`](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/transaction/log_page_buffer.c#L10154)는 경우에 따라 심볼릭 링크를 만든다. 그대로 사전 검사에 쓰면 검사만으로 파일이 생길 수 있다.
- 제어 파일이 올바른데 파일 이름 변경이나 디스크 쓰기가 실패하는 경우까지 이 이슈에서 다룰지 정해야 한다.

관련 이슈는 다음과 같다.

- [CBRD-28851](https://jira.cubrid.org/browse/CBRD-28851): 임시 데이터 용도 볼륨이 있는 DB의 `renamedb` 가 debug 빌드에서 assert로 중단되는 문제이다. 이 이슈가 나온 PR #9437의 이슈이다.
- [CBRD-26542](https://jira.cubrid.org/browse/CBRD-26542): CUBRID Manager Server에서 잘못된 볼륨 인자로 `renamedb` 를 부를 때의 같은 증상을 다뤘고 해결되었다. 이 이슈는 `renamedb` 유틸리티 자체의 검사를 다룬다.
