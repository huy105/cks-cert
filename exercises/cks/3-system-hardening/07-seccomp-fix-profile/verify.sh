#!/usr/bin/env bash
set -u
NS=cks-307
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

ex() { kubectl -n "$NS" exec locked-app -c app -- sh -c "$1"; }
jp() { kubectl -n "$NS" get pod locked-app -o jsonpath="$1" 2>/dev/null; }
PROF=/var/lib/kubelet/seccomp/profiles/restrict-fs.json

pod_running() { [ "$(jp '{.status.phase}')" = Running ] && [ "$(jp '{.status.containerStatuses[0].ready}')" = true ]; }
pod_localhost() {
  local t p
  t=$(jp '{.spec.containers[?(@.name=="app")].securityContext.seccompProfile.type}')
  p=$(jp '{.spec.containers[?(@.name=="app")].securityContext.seccompProfile.localhostProfile}')
  [ -z "$t" ] && { t=$(jp '{.spec.securityContext.seccompProfile.type}'); p=$(jp '{.spec.securityContext.seccompProfile.localhostProfile}'); }
  [ "$t" = Localhost ] && [ "$p" = profiles/restrict-fs.json ]
}
not_priv() { [ "$(jp '{.spec.containers[0].securityContext.privileged}')" != true ]; }
filtered() { ex 'grep ^Seccomp: /proc/1/status' | grep -q '2$'; }
denied() { local o; o=$(ex "$1" 2>&1); echo "$o" | grep -qi 'operation not permitted'; }
mkdir_denied()   { denied 'mkdir /tmp/verify-d'; }
symlink_denied() { denied 'ln -sf /etc/hostname /tmp/verify-l'; }
others_ok()      { ex 'echo ok > /tmp/verify-f && chmod 600 /tmp/verify-f && cat /tmp/verify-f && rm /tmp/verify-f && test -s /tmp/heartbeat'; }
has_mkdirat()    { nx "grep -q '\"mkdirat\"' $PROF"; }
default_allow()  { nx "grep -Eq '\"defaultAction\"[[:space:]]*:[[:space:]]*\"SCMP_ACT_ALLOW\"' $PROF"; }

chk "Pod locked-app Running và Ready" pod_running
chk "Pod vẫn dùng Localhost profile profiles/restrict-fs.json" pod_localhost
chk "Container không dùng privileged" not_priv
chk "Process trong pod bị seccomp filter (Seccomp: 2)" filtered
chk "profile: defaultAction là SCMP_ACT_ALLOW (chỉ chặn syscall được yêu cầu)" default_allow
chk "profile có chặn cả mkdirat" has_mkdirat
chk "mkdir bị Operation not permitted" mkdir_denied
chk "ln -s bị Operation not permitted" symlink_denied
chk "Thao tác khác vẫn chạy (ghi/chmod/xoá file, heartbeat)" others_ok
finish
