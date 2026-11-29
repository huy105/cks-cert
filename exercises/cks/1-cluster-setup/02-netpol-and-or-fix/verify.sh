#!/usr/bin/env bash
# Verify bài 1-02
set -u
NS=cks-102
PASS=0; TOTAL=0

chk() {
  local desc="$1"; shift
  TOTAL=$((TOTAL+1))
  if "$@" >/dev/null 2>&1; then echo "[PASS] $desc"; PASS=$((PASS+1)); else echo "[FAIL] $desc"; fi
}
reach() { kubectl -n "$1" exec "$2" -- wget -T 3 -qO- "http://$AIP:80"; }
unreach() { ! kubectl -n "$1" exec "$2" -- wget -T 3 -qO- "http://$AIP:80"; }

AIP=$(kubectl -n "$NS" get pod api -o jsonpath='{.status.podIP}')

chk "NetworkPolicy allow-web vẫn tồn tại" kubectl -n "$NS" get netpol allow-web
chk "prod/web -> api:80 được phép" reach cks-102-prod web
chk "prod/batch -> api:80 bị chặn" unreach cks-102-prod batch
chk "cks-102/web (cùng ns) -> api:80 bị chặn" unreach "$NS" web
chk "dev/web -> api:80 bị chặn" unreach cks-102-dev web
chk "Policy chỉ là Ingress (không có Egress)" bash -c "! kubectl -n $NS get netpol allow-web -o jsonpath='{.spec.policyTypes[*]}' | grep -q Egress"

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
