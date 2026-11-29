#!/usr/bin/env bash
set -u
NS=cks-301
HELPER=node-helper
PASS=0; TOTAL=0
chk() { local d="$1"; shift; TOTAL=$((TOTAL+1)); if "$@" >/dev/null 2>&1; then PASS=$((PASS+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }
finish() { echo "SCORE $PASS/$TOTAL"; [ "$PASS" -eq "$TOTAL" ]; exit $?; }

command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }
NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
[ -z "$NODE" ] && { echo "[SKIP] chưa chạy setup.sh"; exit 0; }
kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1 || { echo "[SKIP] thiếu node-helper, chạy lại setup.sh"; exit 0; }
nx() { kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c "$1"; }
ex() { kubectl -n "$NS" exec secure-app -c app -- sh -c "$1"; }

prof_enforce() { nx 'cat /sys/kernel/security/apparmor/profiles' | grep -q '^k8s-deny-write (enforce)'; }
pod_running() { [ "$(kubectl -n "$NS" get pod secure-app -o jsonpath='{.status.phase}')" = Running ]; }
pod_on_node() { [ "$(kubectl -n "$NS" get pod secure-app -o jsonpath='{.spec.nodeName}')" = "$NODE" ]; }
pod_profile() {
  local t p a
  t=$(kubectl -n "$NS" get pod secure-app -o jsonpath='{.spec.containers[?(@.name=="app")].securityContext.appArmorProfile.type}')
  p=$(kubectl -n "$NS" get pod secure-app -o jsonpath='{.spec.containers[?(@.name=="app")].securityContext.appArmorProfile.localhostProfile}')
  [ -z "$t" ] && { t=$(kubectl -n "$NS" get pod secure-app -o jsonpath='{.spec.securityContext.appArmorProfile.type}'); p=$(kubectl -n "$NS" get pod secure-app -o jsonpath='{.spec.securityContext.appArmorProfile.localhostProfile}'); }
  [ "$t" = Localhost ] && [ "$p" = k8s-deny-write ] && return 0
  a=$(kubectl -n "$NS" get pod secure-app -o jsonpath='{.metadata.annotations.container\.apparmor\.security\.beta\.kubernetes\.io/app}')
  [ "$a" = localhost/k8s-deny-write ]
}
confined() { ex 'cat /proc/1/attr/current' | grep -q 'k8s-deny-write (enforce)'; }
write_tmp_denied() { local o; o=$(ex 'touch /tmp/x' 2>&1); echo "$o" | grep -qi 'permission denied'; }
write_root_ok() { ex 'touch /root/ok && test -f /root/ok'; }
file_exists() { nx 'test -s /etc/apparmor.d/k8s-deny-write'; }

chk "profile file /etc/apparmor.d/k8s-deny-write tồn tại trên node $NODE" file_exists
chk "profile k8s-deny-write đã load ở chế độ enforce" prof_enforce
chk "Pod secure-app Running" pod_running
chk "Pod chạy trên node $NODE" pod_on_node
chk "Pod dùng appArmorProfile Localhost k8s-deny-write cho container app" pod_profile
chk "Process trong container bị confine bởi k8s-deny-write (enforce)" confined
chk "Ghi vào /tmp bị Permission denied" write_tmp_denied
chk "Ghi vào /root vẫn được (profile không chặn quá tay)" write_root_ok
finish
