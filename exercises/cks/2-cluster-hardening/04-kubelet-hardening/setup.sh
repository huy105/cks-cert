#!/usr/bin/env bash
# Setup bài 2-04: đặt kubelet vào trạng thái không an toàn (có backup)
set -u
CFG=/var/lib/kubelet/config.yaml
BACKUP_DIR=/root/cks-backup
BACKUP="$BACKUP_DIR/kubelet-config.yaml.cks-204"

if [ ! -f "$CFG" ] || ! command -v systemctl >/dev/null 2>&1; then
  echo "[SKIP] Không thấy $CFG hoặc systemctl - hãy chạy trên node kubeadm."
  exit 0
fi
if [ "$(id -u)" -ne 0 ]; then
  echo "[SKIP] Cần quyền root để sửa $CFG."
  exit 0
fi

mkdir -p "$BACKUP_DIR"
[ -f "$BACKUP" ] || cp -p "$CFG" "$BACKUP"

# Đặt: anonymous=true, mode=AlwaysAllow, readOnlyPort=10255
awk '
/^authentication:/ {sec="authn"; print; next}
/^authorization:/  {sec="authz"; print; next}
/^[A-Za-z]/        {sec=""}
sec=="authn" && /^  anonymous:/ {an=1; print; next}
an==1 && /^    enabled:/ {print "    enabled: true"; an=0; next}
sec=="authz" && /^  mode:/ {print "  mode: AlwaysAllow"; next}
/^readOnlyPort:/ {next}
{print}
END {print "readOnlyPort: 10255"}
' "$BACKUP" > "$CFG.new" && cp "$CFG.new" "$CFG" && rm -f "$CFG.new"

systemctl restart kubelet
echo "Đợi kubelet lên..."
for i in $(seq 1 30); do
  systemctl is-active --quiet kubelet && kubectl get nodes >/dev/null 2>&1 && break
  sleep 3
done
echo "Setup xong: kubelet đang ở cấu hình không an toàn (backup: $BACKUP)."
