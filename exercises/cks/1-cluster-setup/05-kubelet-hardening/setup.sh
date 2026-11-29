#!/usr/bin/env bash
# Setup bài 1-05: đặt kubelet vào trạng thái hỏng sẵn (idempotent)
set -u
CFG=/var/lib/kubelet/config.yaml
BK=/root/cks-backup/kubelet-config.yaml

if [ ! -f "$CFG" ]; then
  echo "[SKIP] Không thấy $CFG - máy này không phải node kubeadm. Chạy trên control-plane."
  exit 0
fi
if [ "$(id -u)" -ne 0 ]; then
  echo "[SKIP] Cần quyền root để sửa kubelet config."
  exit 0
fi

mkdir -p /root/cks-backup
[ -f "$BK" ] || cp -p "$CFG" "$BK"

# anonymous.enabled -> true
sed -i '/^  anonymous:/{n;s/enabled: false/enabled: true/}' "$CFG"
# authorization.mode -> AlwaysAllow
sed -i '/^authorization:/{n;s/mode: Webhook/mode: AlwaysAllow/}' "$CFG"
# readOnlyPort -> 10255
sed -i '/^readOnlyPort:/d' "$CFG"
echo "readOnlyPort: 10255" >> "$CFG"

systemctl restart kubelet
for i in $(seq 1 30); do
  systemctl is-active --quiet kubelet && break
  sleep 2
done
sleep 5
echo "Setup xong. Backup: $BK. Kubelet đang ở trạng thái không an toàn."
