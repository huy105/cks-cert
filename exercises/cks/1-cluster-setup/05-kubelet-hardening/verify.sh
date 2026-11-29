#!/usr/bin/env bash
# Verify bài 1-05
set -u
CFG=/var/lib/kubelet/config.yaml
PASS=0; TOTAL=0

if [ ! -f "$CFG" ]; then
  echo "[SKIP] Không thấy $CFG - chạy verify trên node."
  exit 0
fi

chk() {
  local desc="$1"; shift
  TOTAL=$((TOTAL+1))
  if "$@" >/dev/null 2>&1; then echo "[PASS] $desc"; PASS=$((PASS+1)); else echo "[FAIL] $desc"; fi
}

chk "config: authentication.anonymous.enabled=false" bash -c "grep -A1 '^  anonymous:' $CFG | grep -q 'enabled: false'"
chk "config: authorization.mode=Webhook" bash -c "grep -A1 '^authorization:' $CFG | grep -q 'mode: Webhook'"
chk "config: readOnlyPort=0" bash -c "grep -q '^readOnlyPort: 0' $CFG"
chk "kubelet đang active" systemctl is-active --quiet kubelet

if command -v curl >/dev/null 2>&1; then
  code=$(curl -sk -m 5 -o /dev/null -w '%{http_code}' https://127.0.0.1:10250/pods 2>/dev/null)
  chk "Hành vi: request ẩn danh tới kubelet 10250 bị từ chối (401, hiện $code)" test "$code" = "401"
  chk "Hành vi: cổng read-only 10255 không phục vụ" bash -c "! curl -s -m 3 -o /dev/null http://127.0.0.1:10255/pods"
else
  echo "[SKIP] Thiếu curl - bỏ qua kiểm tra hành vi."
fi

NODE=$(hostname | tr 'A-Z' 'a-z')
chk "Node $NODE Ready" bash -c "kubectl get node $NODE -o jsonpath='{.status.conditions[?(@.type==\"Ready\")].status}' | grep -q True"

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
