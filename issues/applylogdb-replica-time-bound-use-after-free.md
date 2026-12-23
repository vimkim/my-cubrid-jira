# applylogdb가 서버에 다시 접속한 뒤 ha_replica_time_bound 대기 메시지에서 해제된 문자열을 읽는다

**한 줄 요약**: `ha_replica_time_bound`를 설정한 replica에서 `applylogdb`가 서버에 한 번이라도 다시 접속하면, 시간 한계에 도달해 멈출 때 남기는 메시지가 이미 해제된 문자열을 읽어 잘못된 시각을 보여 준다. [PR #9455](https://github.com/CUBRID/cubrid/pull/9455)를 리뷰하다가 발견했지만, 그 PR의 변경과 상관없이 이전부터 있던 결함이다.

## Issue Triage

**이슈 수행 목적**: `applylogdb`가 다시 접속한 뒤에도 시간 한계 대기 메시지에 설정한 시각이 그대로 나오고, 해제된 메모리를 읽지 않게 한다.

**이슈 수행 이유**: `la_delay_replica ()`가 `ha_replica_time_bound` 문자열의 포인터를 static 변수에 보관한다. 재접속할 때 파라미터를 다시 읽으면서 그 문자열이 해제되지만, 보관한 포인터는 그대로 남는다. develop `5d86d4e3a3`에서 AddressSanitizer로 재현했다.

**영향**: 시간 한계를 설정해 replica를 멈춰 두는 운영자가 오류 로그에서 잘못된 시각을 본다. 일반 debug 빌드로 재현했을 때는 시각 자리에 다른 HA 파라미터의 값이 나왔다. 시간 한계는 처음에 숫자로 바꾸어 따로 보관하므로 멈추는 시점은 바뀌지 않는다. 데이터가 잘못 반영되거나 프로세스가 비정상 종료되는 것은 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

[AI 작성] 이 본문은 AI가 엔진 코드와 로컬 실행 결과를 보고 작성했다. 실행해서 확인한 것과 코드로만 확인한 것을 나누어 적었다.

`ha_replica_time_bound`는 replica가 지정한 시각까지만 로그를 반영하게 하는 파라미터다. master에서 그 시각 이후에 commit한 트랜잭션을 만나면 `applylogdb`는 반영을 멈추고, 멈춘 이유와 설정한 시각을 오류 로그에 남긴다. 이 메시지가 해제된 메모리를 읽는다.

### 발생 과정

소스 위치는 모두 develop `5d86d4e3a3` 기준이다.

1. 첫 COMMIT을 처리할 때 `la_delay_replica ()`가 `prm_get_string_value (PRM_ID_HA_REPLICA_TIME_BOUND)`가 돌려준 포인터를 static 변수 `replica_time_bound_str`에 저장한다([log_applier.c:14992](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/transaction/log_applier.c#L14992-L15008)). 이 함수는 포인터를 한 번만 읽는다.
2. 서버 연결이 끊기면 `applylogdb`는 프로세스를 끝내지 않고 `retry`로 돌아가 `sysprm_load_and_init ()`을 다시 호출한다([util_cs.c:4446](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/executables/util_cs.c#L4446-L4530)).
3. 파라미터를 다시 설정하면서 `prm_set_string_value ()`가 이전 문자열을 해제한다([system_parameter.c:11887](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/base/system_parameter.c#L11875-L11892)). static 변수는 해제된 주소를 계속 가리킨다.
4. 시간 한계에 도달하면 `la_delay_replica ()`가 대기 메시지를 만들면서 그 주소를 `%s`로 읽는다([log_applier.c:15034](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/transaction/log_applier.c#L15034-L15038)).

### 다른 버전

release/10.2, 11.0, 11.2, 11.3, 11.4의 소스에도 같은 static 포인터, 같은 재접속 경로, 같은 해제 코드가 있다. 코드로만 확인했고 실행하지는 않았다. `Affects Version/s`에는 실행해서 확인한 develop(guava)만 적었다.

### 관련 이슈

- [CBRD-28595](https://jira.cubrid.org/browse/CBRD-28595): 서버 스레드가 해제된 파라미터 값을 읽는 문제를, 서버에서 옛 값을 바로 해제하지 않게 해서 고쳤다. 클라이언트 라이브러리는 지금도 바로 해제하므로 `applylogdb`에는 그 수정이 적용되지 않는다.
- [CBRD-28917](https://jira.cubrid.org/browse/CBRD-28917): 서버가 내려간 것을 어디에서 알았는지에 따라 `applylogdb`가 같은 프로세스에서 다시 접속하지 않고 끝나는 경우를 다룬다. 프로세스가 새로 뜨면 이 결함은 나타나지 않으므로 재현할 때 PID가 유지됐는지 확인해야 한다.

## Test Build

- develop `5d86d4e3a3b9eae79ed458eca6377064eff3c9bb`, Linux x86_64, GCC 11.5
- `log_applier.c`는 위 커밋의 소스를 그대로 컴파일했다. 함께 링크한 debug 클라이언트 라이브러리(`libcubridcs_mc`)는 PR #9455 브랜치에서 빌드했다. 그 PR은 `system_parameter.c`와 `util_cs.c`를 바꾸지 않으므로, 문자열을 해제하는 코드는 위 커밋과 같다.

## Repro

### 실행한 재현

실제 HA 구성 대신, 서버가 필요한 클라이언트 호출만 대체한 작은 프로그램에서 실제 `la_delay_replica ()`와 실제 `sysprm_load_and_init ()`을 차례로 호출했다. `cubrid_ha.conf`에는 다음을 설정했다.

```text
[common]
ha_mode=replica
ha_replica_time_bound="2000-01-01 00:00:00"
ha_node_list=g@h1
ha_db_list=t
```

호출 순서는 다음과 같다.

```c
sysprm_load_and_init ("t", NULL, SYSPRM_LOAD_ALL);
la_delay_replica (1);			/* 시간 한계 이전의 COMMIT: 포인터를 보관한다 */
sysprm_load_and_init ("t", NULL, SYSPRM_LOAD_ALL);	/* 재접속할 때와 같은 호출 */
la_applier_need_shutdown = true;	/* 대기하지 않고 메시지만 남긴다 */
la_delay_replica (time (NULL));		/* 시간 한계 도달: 메시지를 만든다 */
```

### 제안하는 HA 재현 절차 (실행하지 않음)

1. replica 노드의 `cubrid_ha.conf`에 `ha_replica_time_bound`를 몇 분 뒤의 시각으로 설정하고 HA를 시작한다.
2. 그 시각 전에 master에서 트랜잭션을 하나 commit해 replica에 반영되게 한다.
3. replica의 데이터베이스 서버를 다시 시작하고, 같은 `applylogdb` 프로세스가 다시 접속했는지 확인한다.
4. 설정한 시각이 지난 뒤 master에서 다시 commit하고, `applylogdb` 오류 로그의 대기 메시지를 확인한다.

## Expected Result

재접속 여부와 상관없이 설정한 시각이 나온다. 두 번째 `sysprm_load_and_init ()`을 빼고 실행하면 다음과 같이 정상으로 나온다.

```text
applylogdb paused since it reached a log record committed on master at 2000-01-01 00:00:00 or later.
```

## Actual Result

일반 debug 빌드에서는 시각 자리에 `ha_node_list`의 값이 나왔다. 해제된 메모리를 읽으므로 환경에 따라 다른 내용이 나올 수 있다.

```text
applylogdb paused since it reached a log record committed on master at g@h1 or later.
```

AddressSanitizer를 켜면 같은 위치에서 오류를 보고한다.

```text
ERROR: AddressSanitizer: heap-use-after-free
READ of size 2
    #2 snprintf
    #3 la_delay_replica
freed by thread T0 here:
    #0 free
    #1 sysprm_release_replaced_value  src/base/system_parameter.c:11969
    #2 prm_set_string_value           src/base/system_parameter.c:11887
    ...
    #9 sysprm_load_and_init_internal  src/base/system_parameter.c:6933
```
