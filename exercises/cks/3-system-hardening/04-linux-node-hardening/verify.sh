#!/usr/bin/env bash
set -u
NS=cks-304
HELPER=node-helper
PASS=0; TOTAL=0
chk() { local d="$1"; shift; TOTAL=$((TOTAL+1)); if "$@" >/dev/null 2>&1; then PASS=$((PASS+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }
finish() { echo "SCORE $PASS/$TOTAL"; [ "$PASS" -eq "$TOTAL" ]; exit $?; }

command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }
NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
[ -z "$NODE" ] && { echo "[SKIP] chưa chạy setup.sh"; exit 0; }
kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1 || { echo "[SKIP] thiếu node-helper, chạy lại setup.sh"; exit 0; }
nx() { kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c "$1"; }
nxo() { nx "$1" 2>/dev/null; }
nx 'test -d /opt/cks-lab-304' >/dev/null 2>&1 || { echo "[SKIP] không thấy /opt/cks-lab-304 trên node, chạy lại setup.sh"; exit 0; }

# 1. SUID
suid_only_legit() { local o; o=$(nxo 'find /opt/cks-lab-304/bin -perm -4000 -type f' | tr -d '\r'); [ "$o" = /opt/cks-lab-304/bin/legit-su ]; }
files_kept()      { nx 'test -f /opt/cks-lab-304/bin/editor && test -f /opt/cks-lab-304/bin/netcat-helper && test -f /opt/cks-lab-304/bin/readme-tool'; }
owner_kept()      { [ "$(nxo 'stat -c %u:%g /opt/cks-lab-304/bin/editor /opt/cks-lab-304/bin/legit-su' | tr -d '\r' | sort -u)" = 0:0 ]; }
# 2. keys
keys_600()  { local o; o=$(nxo 'stat -c %a /opt/cks-lab-304/pki/*.key' | tr -d '\r' | sort -u); [ "$o" = 600 ]; }
keys_root() { local o; o=$(nxo 'stat -c %u:%g /opt/cks-lab-304/pki/*.key' | tr -d '\r' | sort -u); [ "$o" = 0:0 ]; }
crt_kept()  { [ "$(nxo 'stat -c %a /opt/cks-lab-304/pki/ca.crt' | tr -d '\r')" = 644 ]; }
# 3. service
svc_inactive() { ! nx 'systemctl is-active --quiet cks-legacy-ftp.service'; }
svc_not_enabled() { local o; o=$(nxo 'systemctl is-enabled cks-legacy-ftp.service' | tr -d '\r'); [ "$o" != enabled ] && [ "$o" != enabled-runtime ]; }
port_closed() { ! nx "grep -Eq ':0849 [0-9A-F:]+ 0A' /proc/net/tcp /proc/net/tcp6 2>/dev/null"; }
# 4. users
svc_locked() { nxo 'getent shadow svc-legacy' | cut -d: -f2 | grep -q '^!'; }
svc_nologin() { nxo 'getent passwd svc-legacy' | tr -d '\r' | grep -Eq ':(/usr/sbin/nologin|/sbin/nologin|/bin/false|/usr/bin/false)$'; }
svc_exists() { nx 'getent passwd svc-legacy >/dev/null'; }
intern_gone() { ! nx 'getent passwd intern >/dev/null'; }
intern_home_gone() { nx 'test ! -e /home/intern'; }

chk "SUID chỉ còn trên legit-su trong /opt/cks-lab-304/bin" suid_only_legit
chk "Các file đã gỡ SUID vẫn còn (không bị xoá)" files_kept
chk "Owner binary không bị đổi (root:root)" owner_kept
chk "*.key mode 600" keys_600
chk "*.key owner root:root" keys_root
chk "ca.crt giữ nguyên mode 644" crt_kept
chk "cks-legacy-ftp.service không còn active" svc_inactive
chk "cks-legacy-ftp.service không còn enabled (disabled/masked)" svc_not_enabled
chk "TCP 2121 không còn listen" port_closed
chk "svc-legacy vẫn tồn tại" svc_exists
chk "svc-legacy: password đã khoá" svc_locked
chk "svc-legacy: shell là nologin" svc_nologin
chk "user intern đã bị xoá" intern_gone
chk "home /home/intern đã bị xoá" intern_home_gone
finish
