# [RND-2534] [dev2] 개발 2팀 개발 서버 및 컨테이너 설치 현황

<http://jira.cubrid.com/browse/RND-2534>

> **문서 범위**: 개발 2팀 공용 개발 서버 `dev2`(`192.168.4.2`)의 핵심 사양, 접속 정보, 컨테이너 IP 할당, 호스트 확정 운영 설정, 긴급 대응 및 알려진 제약을 정리하는 운영 허브다.
> 장애·OOM 예방 상세는 [RND-2930](http://jira.cubrid.com/browse/RND-2930), NVMe 공간 할당 상세는 [RND-2851](http://jira.cubrid.com/browse/RND-2851)에서 관리한다.
> (2025-06 ~ 2026-07 댓글 22건의 유효 항목은 본문과 `RND-2930`에 통합 반영, 최종 정리: 2026-12-08)

## 1. 한눈에 보기 (사양 · 네트워크 · 관련 문서)

### 서버 사양 및 네트워크

| 항목 | 값 | 비고 |
|---|---|---|
| Host OS / Kernel | Rocky Linux 9.6 / `Linux 5.14.0-570.30.1.el9_6.x86_64` | 개발 서버 본체 |
| Memory / Swap | RAM `251 GiB` / Swap `36 GiB` | `4G` LVM + `32G` `/home/.swapfile` |
| Network | `eno1`, Host IP `192.168.4.2/24`, Gateway `192.168.4.1` | 할당 가능 대역: `192.168.4.3` - `192.168.4.254` |
| Storage | `/` `70G`, `/home` `5.2T`, `/boot` `960M`, `/mnt/nvme/data-1`~`8` (`4TB`, 각 `466G`) | Podman `graphroot`는 `/home` 아래 배치 |
| Container OS | Rocky Linux 8.10 (`quay.io/rockylinux/rockylinux:8-ubi-init`) | GCC 8 지원 및 systemd 기반 |

### 관련 하위 이슈 및 저장소

| 구분 | 링크 | 역할 |
|---|---|---|
| 장애·OOM 예방 | [RND-2930](http://jira.cubrid.com/browse/RND-2930) | 4단계 메모리 보호, `earlyoom`/`systemd-oomd`, `dev2-recovery-guard`, `dev2-diagnostics`, 32 GiB 스왑, 장애 보고 절차 |
| NVMe 공간 할당 | [RND-2851](http://jira.cubrid.com/browse/RND-2851) | `/mnt/nvme/data-1`~`8` (각 `466 GiB`) 할당, 마운트 및 LVM 안내 |
| 컨테이너 관리 저장소 | [cubrid-dev2-server](https://github.com/vimkim/cubrid-dev2-server) | 컨테이너 정의(`containers.yaml`), 생성/관리 도구, `cpu-performance` 스크립트 |
| 장애 분석 저장소 | [cubrid-dev2-server-failures](https://github.com/vimkim/cubrid-dev2-server-failures) | 장애 분석 보고서, OOM 예방 스택 배포/롤백 스크립트, 디스크 점검 |

## 2. 접속 및 컨테이너 IP 할당

### 호스트 접속 계정

| 계정 | 용도 | 비밀번호 | 관리 원칙 |
|---|---|---|---|
| `root` | 서버 관리 | `cubridroot1234!@#$` | 개발 서버 공용 관리 계정 |
| `dev` | 공용 개발 계정 | `cubriddev1234!@#$` | 개발 서버 공용 접속 계정 |
| 개인 계정 | 필요 시 추가 | 계정 생성 시 설정 | `sudo useradd -m <user> && sudo usermod -aG wheel <user>` (공용 서버 직접 접근이므로 sudo 부여 전 영향 범위 확인) |

### 컨테이너 접속

```bash
ssh <user>@192.168.4.<assigned-octet>
# initial password: changeme
# example: ssh hornetmj@192.168.4.101
```

### 컨테이너 IP 할당 (`containers.yaml` 기준)

각 사용자는 `192.168.4.x` 대역에서 마지막 옥텟 10개씩을 사용한다.

| 담당자 / 구분 | IP 마지막 옥텟 | 계정 (`user`) | 등록 컨테이너 (`containers.yaml`) |
|---|---|---|---|
| 민준 | `100` - `109` | `hornetmj` | `hornetmj1`~`5` (`101`~`105`) |
| 유형규 | `110` - `119` | `hgryoo` | `hgryoo1`~`2` (`111`~`112`) |
| 유영준 | `120` - `129` | `youngjun` | `youngjun1`~`6` (`121`~`126`) |
| 이연준 | `130` - `139` | `yeunjun` | `yeunjun1`~`2` (`131`~`132`) |
| 김희수 | `140` - `149` | `heexoo` | `heexoo1`~`4` (`141`~`144`) |
| 김대현 | `150` - `159` | `vimkim` | `vimkim1`~`2` (`151`~`152`, `enabled: false`) |
| 인치준 | `160` - `169` | `chijun` | `chijun1`~`4` (`161`~`164`) |
| `lht1199` | `180` - `189` | `lht1199` | `lht1199-1`~`2` (`181`~`182`) |
| 공용 DB | `200` - `209` | `pgsql`, `mysql` | `pgsql1`~`2` (`201`~`202`), `mysql1`~`2` (`203`~`204`) |

컨테이너 추가 및 수정 절차는 [cubrid-dev2-server](https://github.com/vimkim/cubrid-dev2-server) 저장소의 `containers.yaml`과 [README](https://github.com/vimkim/cubrid-dev2-server#readme)를 기준으로 관리한다.

## 3. 호스트 확정 운영 설정

| 항목 | 현재 확정값 / 경로 | 적용 이유 및 근거 |
|---|---|---|
| 기본 부팅 타겟 | `multi-user.target` (`systemctl get-default`) | GUI 없는 서버 모드 유지 |
| SELinux | `Permissive` (`/etc/selinux/config`) | `disabled` 설정 시 재부팅 후 systemd 컨테이너에서 `failed to mount shm tmpfs` 오류 방지 ([podman#14376](https://github.com/containers/podman/issues/14376)) |
| Podman 저장소 | `graphroot` / `runroot` → `/home/podman/containers/...` (`/etc/containers/storage.conf`) | `/` 70G 포화 방지 (`/home` 5.2T 활용) |
| Podman 소켓 · 로그 | `podman.socket` / `podman.service` 활성, `--log-level=error --time=0` override | Docker 서드파티 툴(`lazydocker` 등) 사용 시 `journalctl` HTTP GET 로그 도배 방지 |
| `inotify` 한도 | `max_user_instances=8192`, `max_user_watches=1048576`, `max_queued_events=262144` (`/etc/sysctl.conf`) | 기본값(`128`) 부족으로 인한 systemd 컨테이너 `failed to connect to bus` 오류 방지 |
| THP | `never` (`transparent_hugepage=never` 커널 인자) | RDBMS 성능 저하 및 OOM 유발 방지 ([RND-2386](http://jira.cubrid.com/browse/RND-2386)) |
| CPU Governor | `performance` 고정 ([cpu-performance](https://github.com/vimkim/cubrid-dev2-server/tree/main/cpu-performance)) | 재부팅 후 `schedutil`로 복귀하는 문제 해결 |
| 메모리 · 스왑 · OOM 보호 | `vm.swappiness=10`, 32 GiB XFS 스왑파일 + 4단계 OOM 방어·복구 가드 | 상세 구조·임계치·점검은 [RND-2930](http://jira.cubrid.com/browse/RND-2930) 참조 (기존 `earlyoom`·`cubrid-dev2-custom-watchdog` 통합) |

## 4. 긴급 대응 및 자주 쓰는 운영 명령

### 4.1 서버 중단 시 서초 IDC 현장 점검

서버가 멈추고 원격 접속으로 상태 확인·복구가 불가능하면 서초 IDC에 직접 방문해 장비 상태를 점검한다. 방문 전후 아래 절차로 랙 문 개방과 폐쇄를 요청한다.

| 항목 | 내용 |
|---|---|
| 고객센터 | `1566-3210` - SK브로드밴드 서초IDC센터(인터넷데이터센터) 기업 고객센터 |
| 요청 시점 | 데이터센터 도착할 때쯤 전화한다. 주말에도 가능하다. |
| 대상 랙 | `R2FW157` |
| 연락처 | `010-3284-0075` |

전화 요청 문구:

```text
안녕하세요.
큐브리드의 김대현이라고 합니다.
랙 문 개방 요청드리려고 합니다.
R2FW157번 랙 문 개방 부탁드립니다.
연락처는 010-3284-0075입니다.
```

작업이 끝나면 다시 고객센터에 전화해 랙 문을 닫아달라고 요청한다. 문이 잠기는 것을 직접 확인한 뒤 서류를 작성하고 나온다.

> **주의**: 하프랙 구성이므로 하단 작업 후 랙 문 잠금 상태를 반드시 직접 확인한다. 상단(그로우시스템) 랙에 문제가 생겼을 때 책임 소재를 분리하기 위해서다.

### 4.2 자주 쓰는 운영 · 진단 명령

```bash
# 중지된 컨테이너 재시작
sudo podman start $(sudo podman ps -aq --filter status=exited)

# 방화벽 확인 및 포트 외부 접속 허용 예시 (8000/tcp)
sudo firewall-cmd --list-all
sudo firewall-cmd --add-port=8000/tcp --permanent && sudo firewall-cmd --reload

# 디스크 I/O 및 컨테이너별 리소스 점검
sudo iostat -x 1
sudo dstat -d --top-io
sudo podman stats

# 커널 OOM Killed 프로세스 단순 조회 (보호·진단 데몬 전체 점검은 RND-2930 참조)
journalctl -k -g "Killed process"
```

- **컨테이너별 Open Files 점검**: [count-open-files-per-container.sh](https://github.com/vimkim/my-cubrid/blob/main/bin/count-open-files-per-container.sh) 실행 후 결과 확인

## 5. 알려진 제약 · 트러블슈팅 및 Open Items

| 항목 | 현상 / 원인 | 우회 · 결정 필요 사항 |
|---|---|---|
| 컨테이너 `pids.max=2048` 제한 (미해결) | `cubrid-testcases-private/HA/shell/_12_bts_issue/cbrd_22207` 수행 시 `ulimit -u`가 65535여도 `cubrid broker start`에서 `fork: resource temporarily unavailable` 및 무한 코어덤프 발생 (Podman 기본 `/sys/fs/cgroup/pids.max=2048`) | **임시**: `MAX_NUM_APPL_SERVER` / `MIN_NUM_APPL_SERVER`를 `300 -> 3`으로 제한<br>**근본 후보**: 새 컨테이너 생성 시 `--pids-limit=-1` 적용 (미검증) |
| 컨테이너 재시작 시 `/etc/hosts` 초기화 | Podman/Docker가 재시작마다 `/etc/hosts`를 동적으로 재생성함 | **권장**: 컨테이너 생성 시 `--add-host` / `extra_hosts` 사용 (재생성 없이 변경 불가)<br>**임시**: 재실행 시 백업된 `/etc/hosts` 복구 (`/etc/hosts` volume mount 비권장) |
| CentOS 6 레거시 빌드 (CUBRIDCI 컨테이너) | ① `./build.sh dist` 결과 `tar.gz`에 `0000` 찍힘<br>② 11.3 미만 빌드 시 CPack RPM 실패 (CMake 3.2x 문법 비호환) | ① `.bashrc`에 `export PATH=/opt/rh/sclo-git212/root/usr/bin:$PATH` 추가 (`git 1.7.1 -> 2.12.2`)<br>② CMake 다운그레이드, 10.2~11.3 전용 빌드 컨테이너 배포(`cubrid/cubridci` 브랜치 참고), 또는 `build.sh`에서 RPM CPack 제거 |
| 호스트 `ulimit -n` (`nofile=1024`) | 프로세스별 FD 기본 한도가 낮음 (`core=unlimited`, `stack=8192 KB`) | 빌드/테스트 워크로드에서 실제 병목 확인 시 상향 여부 결정 |
| 비밀번호 관리 정책 (Open) | `root`/`dev` 및 컨테이너 초기 비밀번호 평문 공유 중 | 공유 위치와 rotation 주기를 별도 보안 채널에서 추후 확정 |
