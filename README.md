# travel-platform-aws: Travel Sphere 배포 기록과 Docker 구성

> 여행 계획·채팅 서비스를 2025년에 AWS EC2에 직접 배포한 기록과, 같은 서비스를 명령 하나로 다시 띄우는 Docker Compose 구성입니다.

**포트폴리오 PDF:** [Travel Sphere 포트폴리오 보기](https://drive.google.com/file/d/1aZzBDxMfVpkDcgtCaGSQ6Lq-m5SLxGck/view?usp=sharing) (AWS 배포·문제 해결·Docker 구성·장애 시험, 16장)

![CI](https://github.com/hyeonu8745/travel-platform-aws/actions/workflows/ci.yml/badge.svg)

프로젝트 소개: [Travel_Sphere](https://github.com/hyeonu8745/Travel_Sphere) · 전체 코드와 Android 앱: [travel-platform](https://github.com/hyeonu8745/travel-platform)

## 두 번의 배포

| | 2025.12 AWS EC2 | 2026.12 Docker Compose |
|---|---|---|
| 설치 | 서버에 접속해 하나씩 설치 | `docker compose up` |
| 화면 | Nginx | Nginx |
| API, 채팅 | PM2, 브라우저가 3000번 포트로 직접 접속 | Nginx를 거쳐서만 접속 |
| DB | 같은 서버에 설치한 MySQL | MySQL 8.4 컨테이너, 내부망에서만 접속 |
| 밖으로 여는 웹 서비스 포트 | 80, 3000 | 80 |
| 꺼졌을 때 | PM2가 다시 켬 | Docker가 다시 켬 |
| 배포 확인 | 직접 눈으로 | GitHub Actions에서 자동으로 |
| 상태 | 무료 기간이 끝나 내림 | 언제든 다시 실행 가능 |

## 2025.12: AWS EC2에 직접 배포

![EC2 배포 구성](docs/images/architecture_ec2_2025.png)

![EC2에서 PM2로 실행한 화면](docs/images/ec2-pm2.png)

배포하면서 겪은 문제입니다.

- **한글이 `???`로 표시:** 테이블의 문자셋을 `utf8mb4`로 바꿔 해결했습니다.
- **화면 파일 복사 실패:** Nginx가 읽을 폴더가 없어서, 폴더를 만들고 권한을 준 뒤 다시 복사했습니다. 이때 권한을 `777`로 열었는데, `755`면 충분합니다.
- **브라우저에서 API 접속:** 허용 주소(CORS)를 모두 열어 해결했습니다. 지금은 Nginx가 같은 주소로 넘겨 주므로 열 필요가 없습니다.

## 2026.12: Docker Compose

![Docker Compose 구성](docs/images/architecture.png)

- **켜지는 순서:** MySQL이 준비되면 API가, API가 DB에 연결되면 Nginx가 켜집니다.
- **권한:** API는 root가 아닌 사용자로 실행하고, 업로드 폴더에만 쓸 수 있습니다.
- **데이터:** DB와 사진은 볼륨에 있어서 컨테이너를 다시 만들어도 남습니다.
- **로그:** 컨테이너마다 10MB 파일 3개까지만 남겨 디스크가 차지 않게 합니다.

| 파일 | 내용 |
|---|---|
| [docker-compose.yml](docker-compose.yml) | 서비스 3개, 헬스 체크, 볼륨 |
| [frontend/nginx.conf](frontend/nginx.conf) | 화면, API와 채팅(WebSocket) 프록시, 업로드 제한, 캐시 |
| [scripts/smoke-test.sh](scripts/smoke-test.sh) | 배포 뒤 자동 확인 |
| [.github/workflows/ci.yml](.github/workflows/ci.yml) | 통합 테스트, 빌드, 배포 확인 |

## 배포 확인 결과

GitHub Actions가 코드를 올릴 때마다 실행합니다.

```
[통과] Nginx -> API -> MySQL 연결
[통과] 웹 화면
[통과] 회원가입, 로그인, 한글 저장
[통과] 채팅 WebSocket 연결
[통과] 3MB 사진 올리기
[통과] API와 MySQL 포트는 밖에서 닫혀 있음
[통과] API가 꺼진 뒤 자동 복구 (1초)
[통과] MySQL이 꺼진 뒤 자동 복구 (4초)
[통과] MySQL이 꺼져 있어도 웹 화면은 나오고, /health는 503으로 알림
[통과] MySQL을 다시 켜면 API 재시작 없이 회복
[통과] 컨테이너를 다시 만들어도 계정과 사진 유지
```

### 무엇이 꺼지면 어떻게 되나

| 꺼진 것 | 그동안 | 회복 |
|---|---|---|
| API | 화면은 열리고, 로그인·채팅 등은 멈춤 | Docker가 다시 켬. 2초 안에 응답 |
| MySQL | 화면은 열리고, 로그인·글 등은 오류. API는 꺼지지 않음 | Docker가 다시 켬. 약 4초 뒤 API가 저절로 다시 연결 |
| Nginx, 서버 자체 | 전체 중단 | 한 대뿐이라 대신할 곳이 없음 |

MySQL과 API는 자동 확인에서 직접 꺼 본 결과이고, Nginx와 서버는 구성을 보고 정리했습니다.

## 프로세스를 늘리지 않은 이유

API 프로세스 수를 바꿔 가며 두 사람이 메시지를 40번 주고받게 했습니다.

| 프로세스 | 전달된 메시지 |
|---|---|
| 1개 | 40 / 40 |
| 2개 | 19 / 40 |

채팅방에 누가 있는지는 프로세스마다 따로 기억합니다. 두 사람이 서로 다른 프로세스에 연결되면 메시지가 전달되지 않습니다. 여러 개로 늘리려면 Redis 어댑터로 메시지를 공유해야 합니다.

## 실행 방법 (Windows cmd)

준비물: Docker Desktop

```
git clone https://github.com/hyeonu8745/travel-platform-aws.git
cd travel-platform-aws
copy .env.example .env
notepad .env
```

`.env`에 `DB_PASSWORD`, `DB_ROOT_PASSWORD`, `JWT_SECRET_KEY`를 채우고 실행한 뒤 http://localhost 로 접속합니다.

```
docker compose up -d --build
docker compose ps
docker compose logs -f backend
```

멈출 때는 `docker compose down`입니다. 데이터까지 지우려면 `docker compose down -v`를 씁니다.

## 알려진 한계

- **HTTPS 없음:** 도메인과 인증서가 필요합니다. 지금 구성은 HTTP만 받습니다.
- **단일 장애 지점:** 서버, API, DB가 모두 하나씩입니다.
- **백업 없음:** 볼륨은 컨테이너를 지워도 남지만, 서버 디스크가 고장 나면 사라집니다.
- **AWS 재배포:** Docker 구성은 GitHub Actions에서 확인했고, EC2에 다시 올려 보지는 않았습니다.

## 만든 방식

2025년에는 Gemini로 코드를 작성했고, 문제가 많아 직접 고치면서 EC2에 배포했습니다. 2026년 12월에는 Claude로 코드를 점검해 고치고 Docker 구성과 자동 확인을 추가했습니다.
