#!/bin/bash
# 台灣端轉送站：抓市府停車資料 → 送到 VPS 的收件匣（市府新網址從海外連不到）
# 需要：在台灣網路上的電腦、能用 ssh 登入 VPS（預設用 ~/.ssh/config 裡的 vps）
# 每分鐘跑一次即可；失敗就安靜結束，等下一分鐘再試
API="https://hisparkweb.hccg.gov.tw/OpenData/GetParkInfo"
HOST="${PARK_HOST:-vps}"
tmp=$(mktemp) || exit 1
trap 'rm -f "$tmp"' EXIT
fail() { echo "$(date '+%F %T') $1" >&2; exit 1; }

curl -fsS --connect-timeout 8 -m 20 -o "$tmp" "$API" || fail "抓市府資料失敗"
head -c 2 "$tmp" | grep -q '^\[{' || fail "市府回傳的不是停車資料（空的或網頁）"
ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" \
  'mkdir -p ~/parking-inbox && cat > ~/parking-inbox/.new && mv ~/parking-inbox/.new ~/parking-inbox/parkinfo.json' \
  < "$tmp" || fail "送到 VPS 失敗"
