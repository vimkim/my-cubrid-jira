1번(빈 slot probe의 거짓 오류 로그)에 덧붙일 관찰입니다. CBRD-28377(PR #8757) 검증 중에 확인했습니다.

- 오류 로그 한 줄로 끝나지 않습니다. `ER_SP_UNKNOWN_SLOTID`(-46)는 `call_stack_dump_activation_list` 의 기본값(`call_stack_dump_error_codes`, `system_parameter.c`)에 들어 있어서, `er_set ()` 할 때 오류 로그 mutex를 쥔 채 호출 스택을 덤프합니다.
- debug 서버에서 첫 덤프에 약 16초가 걸렸고, 그동안 오류 로그를 쓰려는 다른 스레드가 멈췄습니다. 시나리오: 40000자 값 20행(행마다 3 chunk)을 UPDATE하는 동안 fault injection으로 회수를 다섯 번 미룬 뒤, 회수기가 일부만 지워진 chain을 다시 실행했습니다. fault injection 없이 같은 스크립트를 돌리면 지연이 없었습니다. release 빌드에서는 측정하지 않았습니다.
- CBRD-28377 머지(`26c69b7c69`) 뒤로는 vacuum이 빈 버퍼·페이지 latch 대기 시간 초과에서 회수를 블록 재처리로 넘깁니다. 그래서 이 재실행 경로를 지나는 일이 이전보다 늘어납니다.
- 따라서 1번의 수정 확인에 "재실행 중 -46 호출 스택 덤프가 없다"를 함께 넣으면 좋겠습니다.
