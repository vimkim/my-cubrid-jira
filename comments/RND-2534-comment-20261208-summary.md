# [RND-2534] 정리 안내 댓글 (2026-12-08)

2026-12-08 기준, 위 22건의 댓글 내용을 검토하여 다음과 같이 정리·통합했습니다. (기존 댓글은 이력 및 첨부파일 보존을 위해 유지합니다.)

- **본문으로 통합**: 확정된 호스트 운영 설정(SELinux `Permissive`, `inotify`, THP `never`, CPU Governor `performance`, Podman 소켓 로그 억제), 운영·진단 명령(`firewall-cmd`, `iostat`/`dstat`/`podman stats`, Open Files 점검), 알려진 제약(`pids.max=2048`, `/etc/hosts` 초기화, CentOS 6 빌드 주의), 최신 컨테이너 IP 목록(`containers.yaml` 기준 동기화).
- **[RND-2930](http://jira.cubrid.com/browse/RND-2930)으로 이관·대체**: 초기 OOM 분석/임시 `earlyoom` 설정(`#45000`), `vm.swappiness` 및 스왑 구성(`#46223`), SSH 워치독(`#48048`) 등 장애 관리·OOM 예방·복구 가드 아키텍처 전반.
- **NVMe 공간 할당**: [RND-2851](http://jira.cubrid.com/browse/RND-2851)에서 관리.

향후 `dev2` 서버의 장애 리포트, OOM 예방 가드 변경, 디스크 압박 조사 기록은 `RND-2930` 및 `cubrid-dev2-server-failures` 저장소에서 관리합니다.
