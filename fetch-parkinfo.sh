#!/usr/bin/env bash
# VPS 上由 root cron 每分鐘啟動：把市府停車資料放到網頁讀得到的地方
# 2026-12-15 市府搬到 hisparkweb 新網址，且新網址從海外（VPS 在新加坡）連不到，
# 所以改成「台灣的電腦抓好 → 送進收件匣 → 這支程式檢查後上架」（轉送端見 relay-parkinfo.sh）。
# OUT 的修改時間＝最後一次成功收到資料的時間，log-parkstats.py／check-health.py 靠它判斷轉送有沒有斷。
API="https://hisparkweb.hccg.gov.tw/OpenData/GetParkInfo"
INBOX="${PARK_INBOX:-/home/casper/parking-inbox/parkinfo.json}"
OUT="${PARK_OUT:-/var/www/parking/parkinfo.json}"
PAUSE="${PARK_PAUSE:-20}"

# 只收「有內容」的停車場清單；市府曾回過空的 []，照收會把好資料蓋掉
valid() {
  python3 -I -c '
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
ok = isinstance(d, list) and d and all("PARKNO" in x and "FREEQUANTITY" in x for x in d)
sys.exit(0 if ok else 1)' "$1" 2>/dev/null
}
publish() {  # mktemp 預設 600，nginx 會讀不到，所以先 chmod
  if valid "$1"; then chmod 644 "$1" && mv "$1" "$OUT"; else rm -f "$1"; fi
}
relay_alive() {
  [ -f "$INBOX" ] && [ $(( $(date +%s) - $(stat -c %Y "$INBOX") )) -lt 180 ]
}

for i in 1 2 3; do
  if relay_alive; then
    if [ ! -f "$OUT" ] || [ "$INBOX" -nt "$OUT" ]; then
      tmp=$(mktemp); cp "$INBOX" "$tmp"; publish "$tmp"
    fi
  elif [ "$i" -eq 1 ] && [ $(( 10#$(date +%M) % 10 )) -eq 0 ]; then
    # 轉送斷了：每 10 分鐘試一次直連，市府哪天開放海外就會自己接上
    tmp=$(mktemp)
    if curl -fsS --connect-timeout 5 -m 15 -o "$tmp" "$API" 2>/dev/null; then publish "$tmp"; else rm -f "$tmp"; fi
  fi
  if [ "$i" -lt 3 ]; then sleep "$PAUSE"; fi   # 用 if 寫法確保腳本結尾 exit 0
done
