#!/usr/bin/env bash
# Verify bài 1-03
set -u
NS=cks-103
PASS=0; TOTAL=0

chk() {
  local desc="$1"; shift
  TOTAL=$((TOTAL+1))
  if "$@" >/dev/null 2>&1; then echo "[PASS] $desc"; PASS=$((PASS+1)); else echo "[FAIL] $desc"; fi
}
np() { kubectl -n "$NS" get netpol deny-metadata -o jsonpath="$1"; }

chk "NetworkPolicy deny-metadata tồn tại" kubectl -n "$NS" get netpol deny-metadata
chk "podSelector rỗng (mọi pod)" test "$(np '{.spec.podSelector}')" = "{}"
chk "policyTypes có Egress" bash -c "kubectl -n $NS get netpol deny-metadata -o jsonpath='{.spec.policyTypes[*]}' | grep -qw Egress"
chk "ipBlock cidr 0.0.0.0/0" bash -c "kubectl -n $NS get netpol deny-metadata -o jsonpath='{.spec.egress[*].to[*].ipBlock.cidr}' | grep -qw 0.0.0.0/0"
chk "ipBlock except 169.254.169.254/32" bash -c "kubectl -n $NS get netpol deny-metadata -o jsonpath='{.spec.egress[*].to[*].ipBlock.except[*]}' | grep -qw 169.254.169.254/32"
chk "app gọi được Service web (egress thường + DNS còn hoạt động)" kubectl -n "$NS" exec app -- wget -T 3 -qO- http://web
chk "app KHÔNG gọi được metadata 169.254.169.254" bash -c "! kubectl -n $NS exec app -- wget -T 3 -qO- http://169.254.169.254/latest/meta-data/"

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
