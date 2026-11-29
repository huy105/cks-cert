#!/usr/bin/env bash
set -u
NS=cks-305
HELPER=node-helper
PASS=0; TOTAL=0
chk() { local d="$1"; shift; TOTAL=$((TOTAL+1)); if "$@" >/dev/null 2>&1; then PASS=$((PASS+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }
finish() { echo "SCORE $PASS/$TOTAL"; [ "$PASS" -eq "$TOTAL" ]; exit $?; }

command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }
NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
[ -z "$NODE" ] && { echo "[SKIP] chưa chạy setup.sh"; exit 0; }
kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1 || { echo "[SKIP] thiếu node-helper, chạy lại setup.sh"; exit 0; }
nx() { kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c "$1"; }
ex() { kubectl -n "$NS" exec broken-app -c app -- sh -c "$1"; }

prof_enforce() { nx 'cat /sys/kernel/security/apparmor/profiles' | grep -q '^k8s-no-net (enforce)'; }
not_old_name() { ! nx 'cat /sys/kernel/security/apparmor/profiles' | grep -q '^k8s-no-network'; }
pod_running() { [ "$(kubectl -n "$NS" get pod broken-app -o jsonpath='{.status.phase}')" = Running ]; }
pod_ref() {
  local p
  p=$(kubectl -n "$NS" get pod broken-app -o jsonpath='{.spec.containers[?(@.name=="app")].securityContext.appArmorProfile.localhostProfile}')
  [ "$p" = k8s-no-net ] || [ "$(kubectl -n "$NS" get pod broken-app -o jsonpath='{.metadata.annotations.container\.apparmor\.security\.beta\.kubernetes\.io/app}')" = localhost/k8s-no-net ]
}
confined() { ex 'cat /proc/1/attr/current' | grep -q 'k8s-no-net (enforce)'; }
write_ok() { ex 'touch /tmp/x && test -f /tmp/x'; }

SVC=$(kubectl get svc kubernetes -o jsonpath='{.spec.clusterIP}' 2>/dev/null)
# control: pod không gắn profile phải nối được tới kubernetes:443 (đảm bảo phép thử có ý nghĩa)
control_ok() {
  kubectl -n "$NS" delete pod verify-ctl --ignore-not-found --wait=true >/dev/null 2>&1
  kubectl -n "$NS" run verify-ctl --image=busybox:1.36 --restart=Never --command -- sleep 120 >/dev/null 2>&1 || return 1
  kubectl -n "$NS" wait --for=condition=Ready pod/verify-ctl --timeout=90s >/dev/null 2>&1 || return 1
  kubectl -n "$NS" exec verify-ctl -- nc -z -w 3 "$SVC" 443
}
net_blocked() { ! ex "nc -z -w 3 $SVC 443"; }

chk "profile k8s-no-net đã load ở chế độ enforce" prof_enforce
chk "profile cũ k8s-no-network (sai tên) không được load" not_old_name
chk "Pod broken-app Running" pod_running
chk "Pod vẫn tham chiếu Localhost k8s-no-net" pod_ref
chk "Process trong pod bị confine bởi k8s-no-net (enforce)" confined
chk "Ghi file /tmp/x vẫn được" write_ok
if [ -n "$SVC" ] && control_ok; then
  chk "Pod có profile KHÔNG nối được tới kubernetes:443 (control pod nối được)" net_blocked
else
  TOTAL=$((TOTAL+1)); echo "[FAIL] không chạy được pod control tới kubernetes:443 (kiểm tra mạng pod)"
fi
kubectl -n "$NS" delete pod verify-ctl --ignore-not-found --wait=false >/dev/null 2>&1
finish
