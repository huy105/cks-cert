#!/usr/bin/env bash
set -u
DIR=/tmp/cks-509
KEY=/var/tmp/.cks-509-key
PASS=0; TOTAL=0
ok()   { TOTAL=$((TOTAL+1)); PASS=$((PASS+1)); echo "[PASS] $1"; }
fail() { TOTAL=$((TOTAL+1)); echo "[FAIL] $1"; }

[ -f "$KEY" ] && [ -d "$DIR/bin" ] || { echo "[SKIP] chưa setup (chạy setup.sh trước)"; exit 0; }

DATA=$(base64 -d "$KEY")
SUMS=$(echo "$DATA" | awk '$1=="SUMS"{print $2}')
if [ "$(sha512sum "$DIR/SHA512SUMS" 2>/dev/null | awk '{print $1}')" = "$SUMS" ]; then ok "SHA512SUMS giữ nguyên"; else fail "SHA512SUMS bị sửa hoặc mất"; fi

LEFT=0; BROKEN=0
while read -r name state hash; do
  [ "$name" = "SUMS" ] && continue
  if [ "$state" = bad ]; then
    [ -e "$DIR/bin/$name" ] && LEFT=$((LEFT+1))
  else
    [ "$(sha512sum "$DIR/bin/$name" 2>/dev/null | awk '{print $1}')" = "$hash" ] || BROKEN=$((BROKEN+1))
  fi
done <<< "$DATA"
if [ "$LEFT" -eq 0 ]; then ok "đã xoá hết binary bị sửa đổi"; else fail "còn $LEFT binary không khớp checksum"; fi
if [ "$BROKEN" -eq 0 ]; then ok "các binary hợp lệ còn nguyên"; else fail "$BROKEN binary hợp lệ bị xoá/sửa"; fi

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
