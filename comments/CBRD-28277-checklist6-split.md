[~hornetmj] triage와 확인 감사합니다.

체크리스트 6번은 develop에 남아 있습니다. #9071을 포함한 빌드에서 STORAGE만 바꾸는 ALTER를 실행하니 그 컬럼의 histogram이 지워졌습니다. INVISIBLE만 바꿔도 같습니다.

histogram 삭제 정책을 정해야 하는 문제라서 NEW_HISTOGRAM_KEY로 분리했습니다. 1~5번은 #8843으로 머지되었으므로 이 이슈는 Resolved (Fixed)로 처리하겠습니다.
