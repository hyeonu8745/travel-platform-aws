# ✈️ Travel Sphere — Full Stack Travel Platform (AWS)

> **Web + Android 통합 여행 플랫폼 · AWS EC2/RDS 배포 버전**
> 개인 프로젝트 · 2025년 · 2학년 2학기

> 💻 로컬 개발 버전: [travel-platform](https://github.com/hyeonu8745/travel-platform)

---

## 📌 프로젝트 소개

[travel-platform](https://github.com/hyeonu8745/travel-platform)의 **AWS 클라우드 배포 버전**이다.

로컬 개발 환경에서 완성한 Node.js 백엔드와 React 웹을 **AWS EC2 + RDS(MySQL) + Nginx + PM2** 구성으로 직접 배포하였다. Android 앱은 로컬 버전과 동일하며, Retrofit base URL만 EC2 엔드포인트로 변경하여 연동한다.

---

## 🛠 Tech Stack

### Backend
![Node.js](https://img.shields.io/badge/Node.js-339933?style=flat-square&logo=node.js&logoColor=white)
![Express](https://img.shields.io/badge/Express-000000?style=flat-square&logo=express&logoColor=white)
![Socket.IO](https://img.shields.io/badge/Socket.IO-010101?style=flat-square&logo=socket.io&logoColor=white)
![Sequelize](https://img.shields.io/badge/Sequelize-52B0E7?style=flat-square&logo=sequelize&logoColor=white)
![JWT](https://img.shields.io/badge/JWT-000000?style=flat-square&logo=json-web-tokens&logoColor=white)

### Frontend
![React](https://img.shields.io/badge/React-61DAFB?style=flat-square&logo=react&logoColor=black)
![Vite](https://img.shields.io/badge/Vite-646CFF?style=flat-square&logo=vite&logoColor=white)
![Vercel](https://img.shields.io/badge/Vercel-000000?style=flat-square&logo=vercel&logoColor=white)

### Database & Infra
![AWS EC2](https://img.shields.io/badge/AWS_EC2-FF9900?style=flat-square&logo=amazon-aws&logoColor=white)
![AWS RDS](https://img.shields.io/badge/AWS_RDS-527FFF?style=flat-square&logo=amazon-rds&logoColor=white)
![Nginx](https://img.shields.io/badge/Nginx-009639?style=flat-square&logo=nginx&logoColor=white)
![PM2](https://img.shields.io/badge/PM2-2B037A?style=flat-square&logo=pm2&logoColor=white)

---

## 🏗️ AWS 배포 아키텍처

```
사용자 / Android 앱
  ↓ HTTPS
┌──────────────────────────────────┐
│         Vercel (Frontend)        │
│         React Web Build          │
└──────────────┬───────────────────┘
               │ REST API / WebSocket
               ↓
┌──────────────────────────────────┐
│        AWS EC2 (t3.small)        │
│  ┌────────────────────────────┐  │
│  │   Nginx (포트 80 / 443)    │  │
│  │   Reverse Proxy + SSL      │  │
│  └──────────────┬─────────────┘  │
│                 ↓                │
│  ┌──────────────────────────┐    │
│  │  PM2 (클러스터 모드)      │    │
│  └──────────┬───────────────┘    │
│             ↓                    │
│  ┌──────────────────────────┐    │
│  │  Node.js + Express       │    │
│  │  + Socket.IO (:3000)     │    │
│  └──────────────────────────┘    │
└──────────────┬───────────────────┘
               ↓ Private 통신
┌──────────────────────────────────┐
│   AWS RDS (MySQL 8.0)            │
│   EC2 보안 그룹만 인바운드 허용   │
└──────────────────────────────────┘
```

### 로컬 버전과의 차이점

| 항목 | 로컬 버전 | AWS 버전 (이 레포) |
| --- | --- | --- |
| Backend | localhost:3000 | AWS EC2 (Nginx + PM2) |
| Database | localhost MySQL | AWS RDS (MySQL 8.0) |
| Frontend | localhost:5173 | Vercel |
| Android | Retrofit → localhost | Retrofit → EC2 엔드포인트 (URL만 변경) |
| SSL | 없음 | Let's Encrypt (HTTPS) |

---

## ⚙️ AWS 배포 구성 상세

| 항목 | 내용 |
| --- | --- |
| **EC2 인스턴스** | t3.small (2GB RAM) |
| **RDS** | MySQL 8.0 (단일 AZ) |
| **Nginx** | 리버스 프록시 (80/443 → Node.js 3000) |
| **PM2** | 클러스터 모드 (CPU 코어 수만큼 프로세스) |
| **SSL** | Let's Encrypt + Certbot (HTTPS) |
| **Frontend** | Vercel 자동 배포 (GitHub 연동) |

---

## 🔧 배포 중 해결한 주요 이슈

| 이슈 | 원인 | 해결 방법 |
| --- | --- | --- |
| EC2 메모리 부족 | t2.micro (1GB) 한계 | **t3.small (2GB)로 업그레이드** |
| RDS 연결 거부 | 보안 그룹 인바운드 미설정 | EC2 보안 그룹 ID 기준 인바운드 허용 추가 |
| Node.js 프로세스 종료 | 미처리 예외 발생 시 다운 | **PM2 auto-restart + 클러스터 모드** 적용 |
| CORS 오류 | 배포 도메인 변경 후 설정 누락 | Nginx에서 `Access-Control-Allow-Origin` 헤더 추가 |
| Socket.IO 연결 끊김 | Nginx WebSocket 프록시 설정 누락 | `Upgrade`, `Connection` 헤더 프록시 설정 추가 |

---

## 📄 Nginx 설정 핵심

```nginx
server {
    listen 80;
    server_name your-domain.com;

    location / {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;

        # WebSocket (Socket.IO) 지원
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';

        proxy_set_header Host $host;
        proxy_cache_bypass $http_upgrade;
    }
}
```

---

## 🚀 배포 방법 (EC2 기준)

### 1. EC2 초기 세팅

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y nodejs npm nginx certbot
npm install -g pm2
```

### 2. 레포 클론 및 의존성 설치

```bash
git clone https://github.com/hyeonu8745/travel-platform-aws.git
cd travel-platform-aws/backend
npm install
cp .env.example .env   # RDS 접속 정보, JWT_SECRET 입력
```

### 3. PM2로 서버 실행

```bash
pm2 start app.js --name travel-api -i max   # 클러스터 모드
pm2 save
pm2 startup   # EC2 재시작 시 자동 실행
```

### 4. Nginx 설정 적용

```bash
sudo cp nginx.conf /etc/nginx/sites-available/travel
sudo ln -s /etc/nginx/sites-available/travel /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx
```

### 5. SSL 인증서 발급

```bash
sudo certbot --nginx -d your-domain.com
```

---

## 📁 프로젝트 구조

```
travel-platform-aws/
├── frontend/              # React Web (Vercel 배포)
│   └── src/
│       ├── pages/
│       ├── components/
│       ├── context/
│       └── hooks/
│
├── backend/               # Node.js API (EC2 배포)
│   └── src/
│       ├── controllers/
│       ├── services/
│       ├── repositories/
│       └── config/
│
├── travel_db.sql          # 테이블 DDL
└── travel_db_dump.sql     # 전체 데이터 덤프

※ Android 앱은 travel-platform 레포 그대로 사용.
   Retrofit base URL만 EC2 엔드포인트로 변경하면 연동 완료.
```

---

## 🔐 보안 설정

- RDS: EC2 보안 그룹 ID만 인바운드 허용 (퍼블릭 접근 차단)
- `.env` 파일: EC2 내부에만 존재, Git 미포함
- HTTPS: Let's Encrypt 인증서 90일 자동 갱신
- JWT Secret: 환경변수로만 관리

---

## 💡 클라우드 배포를 통해 배운 점

- **인스턴스 타입 선정**: 단순히 저렴한 것보다 워크로드에 맞는 스펙 선택의 중요성 (t2.micro → t3.small)
- **RDS 보안 그룹**: DB를 퍼블릭으로 열지 않고 EC2 내부 통신만 허용하는 네트워크 설계
- **Nginx 리버스 프록시**: 포트 포워딩, CORS, WebSocket 프록시 헤더 설정
- **PM2 운영**: 클러스터 모드, 자동 재시작, 로그 관리로 무중단 서비스 운영
- **Socket.IO + Nginx**: WebSocket 프록시를 위한 `Upgrade`/`Connection` 헤더 설정의 중요성
- **클라우드 vs 온프레미스**: 이 경험을 바탕으로 졸업 프로젝트에서는 의도적으로 온프레미스 환경을 선택해 자원 최적화를 직접 경험

---

> 📧 jihyeonu910@gmail.com · 🔗 [github.com/hyeonu8745](https://github.com/hyeonu8745)
