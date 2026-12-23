#!/usr/bin/env bash
set -u
NS=cks-306
HELPER=node-helper
PASS=0; TOTAL=0
chk() { local d="$1"; shift; TOTAL=$((TOTAL+1)); if "$@" >/dev/null 2>&1; then PASS=$((PASS+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }
finish() { echo "SCORE $PASS/$TOTAL"; [ "$PASS" -eq "$TOTAL" ]; exit $?; }

command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }
NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
[ -z "$NODE" ] && { echo "[SKIP] chưa chạy setup.sh"; exit 0; }
kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1 || { echo "[SKIP] thiếu node-helper, chạy lại setup.sh"; exit 0; }
nx() { kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c "$1"; }
nxo() { nx "$1" 2>/dev/null | tr -d '\r'; }

UNIT=node-metrics-agent.service
BIN=/usr/local/sbin/kworkerd
ANS=/opt/cks-lab-306/binary-path.txt
PORT=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-port}' 2>/dev/null)
[ -z "$PORT" ] && { echo "[SKIP] chưa chạy setup.sh"; exit 0; }
nx true >/dev/null 2>&1 || { echo "[SKIP] không exec được vào node-helper"; exit 0; }

answer_ok()   { [ "$(nxo "cat $ANS" | tr -d ' \t' | grep -v '^$')" = "$BIN" ]; }
port_closed() { local o; o=$(nx "ss -Hltn 'sport = :$PORT'") || return 1; [ -z "$o" ]; }
not_active()  { local s; s=$(nxo "systemctl is-active $UNIT"); [ -n "$s" ] && [ "$s" != active ] && [ "$s" != activating ] && [ "$s" != reloading ]; }
not_enabled() { nx "s=\$(systemctl is-enabled $UNIT 2>/dev/null); [ \"\$s\" != enabled ] && [ \"\$s\" != enabled-runtime ]"; }
bin_gone()    { nx "test ! -e $BIN"; }
no_proc()     { nx "! ls -l /proc/[0-9]*/exe 2>/dev/null | grep -q -- '-> $BIN'"; }
real_svcs()   { nx 'systemctl is-active --quiet kubelet && systemctl is-active --quiet containerd && ss -Hltn "sport = :22" | grep -q . && ss -Hltn "sport = :10250" | grep -q .'; }
api_ok()      { kubectl get --raw=/readyz; }

chk "$ANS chứa đúng đường dẫn binary của process đáng ngờ" answer_ok
chk "Port đáng ngờ không còn listen" port_closed
chk "Service chứa process đó đã dừng" not_active
chk "Service không tự bật lại khi reboot (disabled/masked)" not_enabled
chk "Binary đã bị xoá" bin_gone
chk "Không còn process nào chạy từ binary đó" no_proc
chk "Service thật vẫn chạy (kubelet, containerd, sshd)" real_svcs
chk "kube-apiserver vẫn ready" api_ok
finish
