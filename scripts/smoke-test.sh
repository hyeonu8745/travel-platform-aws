#!/usr/bin/env bash
# docker compose로 띄운 서비스를 밖에서(Nginx를 거쳐) 확인한다. GitHub Actions에서 실행한다.
set -euo pipefail

BASE="${BASE:-http://localhost}"
ID="smoke$(date +%s)"
TMP="$(mktemp -d)"

ok() { echo "[통과] $1"; }
fail() { echo "[실패] $1"; exit 1; }
status() { curl -s -o "$TMP/body" -w '%{http_code}' "$@"; }

wait_healthy() {
  for _ in $(seq 60); do
    if [ "$(status "$BASE/health" || true)" = 200 ]; then return 0; fi
    sleep 1
  done
  return 1
}

login() {
  status -X POST "$BASE/api/auth/login" -H 'Content-Type: application/json' \
    -d "{\"email\":\"$ID@example.com\",\"password\":\"smoke-password\"}"
}

wait_healthy || fail "60초 안에 서비스가 준비되지 않음"
ok "Nginx -> API -> MySQL 연결"

curl -s "$BASE/" | grep -q 'id="root"' || fail "웹 화면이 나오지 않음"
ok "웹 화면"

[ "$(status -X POST "$BASE/api/auth/register" -H 'Content-Type: application/json' \
  -d "{\"username\":\"$ID\",\"nickname\":\"여행자$ID\",\"email\":\"$ID@example.com\",\"password\":\"smoke-password\"}")" = 201 ] \
  || fail "회원가입: $(cat "$TMP/body")"
[ "$(login)" = 200 ] || fail "로그인"
grep -q "여행자$ID" "$TMP/body" || fail "한글 닉네임이 깨짐"
TOKEN="$(sed -E 's/.*"token":"([^"]+)".*/\1/' "$TMP/body")"
ok "회원가입, 로그인, 한글 저장"

code="$(status --http1.1 --max-time 3 "$BASE/socket.io/?EIO=4&transport=websocket&token=$TOKEN" \
  -H 'Connection: Upgrade' -H 'Upgrade: websocket' \
  -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' || true)"
[ "$code" = 101 ] || fail "채팅 WebSocket 연결 (응답 $code)"
ok "채팅 WebSocket 연결"

# 1MB보다 큰 사진 (Nginx 기본 제한이면 413)
printf '\x89PNG\r\n\x1a\n' > "$TMP/photo.png"
head -c 3000000 /dev/zero >> "$TMP/photo.png"
code="$(status -X POST "$BASE/api/posts" -H "Authorization: Bearer $TOKEN" \
  -F title=photo -F content=photo -F board_id=1 -F "image=@$TMP/photo.png;type=image/png")"
[ "$code" = 201 ] || fail "3MB 사진 올리기 (응답 $code)"
IMAGE="$(sed -E 's/.*"image_url":"([^"]+)".*/\1/' "$TMP/body")"
ok "3MB 사진 올리기"

for port in 3000 3306; do
  if (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; then fail "$port 포트가 밖으로 열려 있음"; fi
done
ok "API와 MySQL 포트는 밖에서 닫혀 있음"

# --- 장애: API 프로세스가 꺼지면 스스로 다시 켜지는가 ---
docker compose exec -T backend node -e 'process.kill(1, "SIGTERM")'
sleep 1
start=$(date +%s)
wait_healthy || fail "API가 꺼진 뒤 복구되지 않음"
ok "API가 꺼진 뒤 자동 복구 ($(( $(date +%s) - start + 1 ))초)"

# --- 장애: MySQL이 꺼지면 스스로 다시 켜지고, API가 다시 연결하는가 ---
db_started() { docker inspect -f '{{.State.StartedAt}}' "$(docker compose ps -aq db)"; }
before="$(db_started)"
start=$(date +%s)
docker compose exec -T db bash -c 'kill 1' || true
for _ in $(seq 60); do
  if [ "$(db_started)" != "$before" ]; then break; fi
  sleep 1
done
[ "$(db_started)" != "$before" ] || fail "MySQL이 다시 켜지지 않음"
wait_healthy || fail "MySQL이 다시 켜진 뒤 API가 연결하지 못함"
ok "MySQL이 꺼진 뒤 자동 복구 ($(( $(date +%s) - start ))초)"

# --- 장애: MySQL이 계속 꺼져 있을 때 ---
docker compose stop db
[ "$(status "$BASE/")" = 200 ] || fail "MySQL이 꺼지자 웹 화면도 안 나옴"
code="$(status --max-time 50 "$BASE/health" || true)"
[ "$code" = 503 ] || fail "MySQL이 꺼졌는데 /health가 503이 아님 (응답 $code)"
ok "MySQL이 꺼져 있어도 웹 화면은 나오고, /health는 503으로 알림"
docker compose start db
wait_healthy || fail "MySQL을 켠 뒤 회복되지 않음"
[ "$(login)" = 200 ] || fail "MySQL을 켠 뒤 로그인"
ok "MySQL을 다시 켜면 API 재시작 없이 회복"

# --- 컨테이너를 모두 지우고 다시 만들어도 데이터가 남는가 ---
docker compose down
docker compose up -d --wait
wait_healthy || fail "다시 만든 뒤 준비되지 않음"
[ "$(login)" = 200 ] || fail "다시 만든 뒤 계정이 사라짐"
[ "$(status "$BASE/uploads/$IMAGE")" = 200 ] || fail "다시 만든 뒤 사진이 사라짐"
ok "컨테이너를 다시 만들어도 계정과 사진 유지"

echo "모두 통과"
