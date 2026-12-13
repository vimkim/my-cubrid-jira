develop `dd84074ab8`(2026-12-10)를 대상으로 엔진 구조를 감사하면서 이 이슈의 분기를 다시 확인했습니다. 백포트 범위를 정할 때 참고해 주세요.

- develop: [vacuum.c:1646-1655](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/query/vacuum.c#L1646-L1655)의 release 분기는 여전히 `page_ptr = obj_ptr;`([vacuum.c:1660](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/query/vacuum.c#L1660)) 전에 `continue`합니다. OOS 조회 지연과 메모리 부족은 그 앞([vacuum.c:1612-1636](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/query/vacuum.c#L1612-L1636))에서 따로 처리하므로, 그 밖의 오류는 아직 같은 페이지를 다시 처리합니다.
- 유지보수 브랜치: `release/10.2`, `release/11.0`, `release/11.2`, `release/11.3`, `release/11.4`에도 같은 분기가 있습니다. 소스만 비교했고 실행 검증은 하지 않았습니다.
- 이 분기는 2018-05-30 커밋 `2cf06f6906`(CBRD-22121, "fix stopping execution on shutdown")에서 들어왔습니다.
- 이 이슈의 Affects Version/s는 지금 `guava`뿐입니다.
