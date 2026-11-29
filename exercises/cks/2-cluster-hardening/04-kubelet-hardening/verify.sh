#!/usr/bin/env bash
# Verify bài 2-04
set -u
CFG=/var/lib/kubelet/config.yaml
pass=0; total=0

ok()  { total=$((total+1)); pass=$((pass+1)); echo "[PASS] $1"; }
bad() { total=$((total+1)); echo "[FAIL] $1"; }

if [ ! -r "$CFG" ]; then
  echo "[SKIP] Không đọc được $CFG - chạy verify trên node bằng root."
  echo "SCORE 0/0"
  exit 1
fi

anon="$(awk '/^authentication:/{s=1;next} /^[A-Za-z]/{s=0} s&&/^  anonymous:/{a=1;next} a&&/^    enabled:/{print $2;exit}' "$CFG")"
mode="$(awk '/^authorization:/{s=1;next} /^[A-Za-z]/{s=0} s&&/^  mode:/{print $2;exit}' "$CFG")"
rop="$(awk '/^readOnlyPort:/{print $2;exit}' "$CFG")"

[ "$anon" = "false" ]   && ok "authentication.anonymous.enabled=false" || bad "anonymous.enabled='$anon' (cần false)"
[ "$mode" = "Webhook" ] && ok "authorization.mode=Webhook" || bad "authorization.mode='$mode' (cần Webhook)"
[ "$rop" = "0" ]        && ok "readOnlyPort=0" || bad "readOnlyPort='$rop' (cần 0)"

systemctl is-active --quiet kubelet 2>/dev/null && ok "kubelet active" || bad "kubelet không active"

# hành vi: port 10255 đóng
if (exec 3<>/dev/tcp/127.0.0.1/10255) 2>/dev/null; then bad "Port 10255 vẫn mở"; else ok "Port 10255 đã đóng"; fi

# hành vi: gọi ẩn danh vào kubelet API phải bị 401
if command -v curl >/dev/null 2>&1; then
  code="$(curl -sk -m 5 -o /dev/null -w '%{http_code}' https://127.0.0.1:10250/pods 2>/dev/null)"
  [ "$code" = "401" ] && ok "Truy cập ẩn danh :10250/pods bị từ chối (401)" || bad "Truy cập ẩn danh :10250/pods trả về $code (cần 401)"
else
  echo "[SKIP] Không có curl, bỏ qua kiểm tra truy cập ẩn danh."
fi

# node Ready
node="$(hostname | tr 'A-Z' 'a-z')"
st="$(kubectl get node "$node" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}' 2>/dev/null)"
if [ -z "$st" ]; then st="$(kubectl get nodes -o jsonpath='{.items[0].status.conditions[?(@.type=="Ready")].status}' 2>/dev/null)"; fi
[ "$st" = "True" ] && ok "Node Ready" || bad "Node chưa Ready (status='$st')"

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
