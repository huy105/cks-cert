#!/usr/bin/env bash
# Bài 6-06 verify (chạy bằng root)
set -u
NS=cks-606
OUT=/root/cks-606/events.log
DEF=/etc/falco/falco_rules.yaml
PASS=0; TOTAL=0
chk(){ TOTAL=$((TOTAL+1)); if [ "$2" = "0" ]; then echo "[PASS] $1"; PASS=$((PASS+1)); else echo "[FAIL] $1"; fi; }

command -v falco >/dev/null 2>&1 || { echo "[SKIP] Không có falco trên máy này"; exit 3; }

RF=$(grep -ls 'CKS606|' /etc/falco/rules.d/*.yaml /etc/falco/falco_rules.local.yaml | head -1)
[ -n "$RF" ] && falco -V "$DEF" -V "$RF" >/dev/null 2>&1
chk "có rule CKS606 hợp lệ trong /etc/falco (rules.d hoặc falco_rules.local.yaml)" $?

systemctl list-units 'falco*' --state=active --no-legend 2>/dev/null | grep -q '\.service'
chk "service Falco đang chạy" $?

# Sinh sự kiện mới để kiểm tra rule thật sự bắt được
M="m606x$RANDOM$RANDOM"
SINCE=$(date '+%Y-%m-%d %H:%M:%S')
kubectl -n $NS exec updater -- sh -c ": shell-$M" >/dev/null 2>&1
kubectl -n $NS exec updater -- apk info "pkg-$M" >/dev/null 2>&1
LOG=""
for _ in 1 2 3 4 5 6 7 8 9 10; do
  sleep 2
  LOG=$(journalctl -u 'falco*' --since "$SINCE" -o cat --no-pager 2>/dev/null)
  printf '%s\n' "$LOG" | grep -q "shell-$M" && printf '%s\n' "$LOG" | grep -q "pkg-$M" && break
done
FMT="Warning CKS606\|[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]+\|$NS\|updater\|agent\|[^|]+\|"
printf '%s\n' "$LOG" | grep -Eq "${FMT}sh -c : shell-$M"
chk "alert live khi spawn shell: priority Warning, output đúng format" $?
printf '%s\n' "$LOG" | grep -Eq "${FMT}apk info pkg-$M"
chk "alert live khi chạy package manager: priority Warning, output đúng format" $?

LINE="CKS606\|[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]+\|$NS\|"
[ -s "$OUT" ] && [ "$(grep -c . "$OUT")" -ge 4 ] && ! grep -Evq "$LINE[^|]+\|[^|]+\|[^|]+\|.+" "$OUT"
chk "events.log có >= 4 dòng và mọi dòng đều là sự kiện CKS606 của namespace $NS đúng format" $?
grep -Eq "$LINE"'cron-job\|runner\|[^|]+\|sh ' "$OUT" 2>/dev/null
chk "events.log ghi nhận shell của pod cron-job" $?
grep -Eq "$LINE"'updater\|agent\|[^|]+\|apk ' "$OUT" 2>/dev/null
chk "events.log ghi nhận package manager của pod updater" $?

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
