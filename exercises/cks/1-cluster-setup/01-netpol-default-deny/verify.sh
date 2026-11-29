#!/usr/bin/env bash
# Verify bài 1-01
set -u
NS=cks-101
PASS=0; TOTAL=0

chk() { # chk "mô tả" lệnh...
  local desc="$1"; shift
  TOTAL=$((TOTAL+1))
  if "$@" >/dev/null 2>&1; then echo "[PASS] $desc"; PASS=$((PASS+1)); else echo "[FAIL] $desc"; fi
}
reach() { kubectl -n "$NS" exec "$1" -- wget -T 3 -qO- "$2"; }
unreach() { ! kubectl -n "$NS" exec "$1" -- wget -T 3 -qO- "$2"; }

BIP=$(kubectl -n "$NS" get pod backend -o jsonpath='{.status.podIP}')
OIP=$(kubectl -n "$NS" get pod other -o jsonpath='{.status.podIP}')

has_deny_all() {
  local n
  for n in $(kubectl -n "$NS" get netpol -o name 2>/dev/null); do
    local sel types
    sel=$(kubectl -n "$NS" get "$n" -o jsonpath='{.spec.podSelector}')
    types=$(kubectl -n "$NS" get "$n" -o jsonpath='{.spec.policyTypes[*]}')
    if [ "$sel" = "{}" ] && echo "$types" | grep -q Ingress && echo "$types" | grep -q Egress; then return 0; fi
  done
  return 1
}

chk "Có policy default-deny (podSelector {}, Ingress+Egress)" has_deny_all
chk "frontend -> backend (theo IP, TCP 80) thông" reach frontend "http://$BIP"
chk "frontend -> backend (theo tên Service, DNS ok) thông" reach frontend "http://backend"
chk "other -> backend (IP) bị chặn" unreach other "http://$BIP"
chk "other -> backend (tên) bị chặn" unreach other "http://backend"
chk "frontend -> other (IP) bị chặn" unreach frontend "http://$OIP"

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
