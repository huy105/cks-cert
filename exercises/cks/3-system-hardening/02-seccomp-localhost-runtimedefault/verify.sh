#!/usr/bin/env bash
set -u
NS=cks-302
HELPER=node-helper
PASS=0; TOTAL=0
chk() { local d="$1"; shift; TOTAL=$((TOTAL+1)); if "$@" >/dev/null 2>&1; then PASS=$((PASS+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }
finish() { echo "SCORE $PASS/$TOTAL"; [ "$PASS" -eq "$TOTAL" ]; exit $?; }

command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }
NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
[ -z "$NODE" ] && { echo "[SKIP] chưa chạy setup.sh"; exit 0; }
kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1 || { echo "[SKIP] thiếu node-helper, chạy lại setup.sh"; exit 0; }
nx() { kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c "$1"; }
ex() { kubectl -n "$NS" exec seccomp-app -c app -- sh -c "$1"; }

profile_file() { nx 'test -s /var/lib/kubelet/seccomp/profiles/deny-chmod.json'; }
pod_running() { [ "$(kubectl -n "$NS" get pod seccomp-app -o jsonpath='{.status.phase}')" = Running ]; }
pod_on_node() { [ "$(kubectl -n "$NS" get pod seccomp-app -o jsonpath='{.spec.nodeName}')" = "$NODE" ]; }
pod_localhost() {
  local t p
  t=$(kubectl -n "$NS" get pod seccomp-app -o jsonpath='{.spec.containers[?(@.name=="app")].securityContext.seccompProfile.type}')
  p=$(kubectl -n "$NS" get pod seccomp-app -o jsonpath='{.spec.containers[?(@.name=="app")].securityContext.seccompProfile.localhostProfile}')
  if [ -z "$t" ]; then
    t=$(kubectl -n "$NS" get pod seccomp-app -o jsonpath='{.spec.securityContext.seccompProfile.type}')
    p=$(kubectl -n "$NS" get pod seccomp-app -o jsonpath='{.spec.securityContext.seccompProfile.localhostProfile}')
  fi
  [ "$t" = Localhost ] && [ "$p" = profiles/deny-chmod.json ]
}
filtered() { ex 'grep ^Seccomp: /proc/1/status' | grep -q '2$'; }
touch_ok() { ex 'touch /tmp/f && test -f /tmp/f'; }
chmod_denied() { local o; o=$(ex 'chmod 777 /tmp/f' 2>&1); echo "$o" | grep -qi 'not permitted\|permission denied'; }

chk "profile /var/lib/kubelet/seccomp/profiles/deny-chmod.json tồn tại trên node $NODE" profile_file
chk "Pod seccomp-app Running" pod_running
chk "Pod seccomp-app chạy trên node $NODE" pod_on_node
chk "Pod dùng seccompProfile Localhost profiles/deny-chmod.json" pod_localhost
chk "Process trong pod bị seccomp filter (Seccomp: 2)" filtered
chk "touch /tmp/f thành công (profile không chặn quá tay)" touch_ok
chk "chmod 777 /tmp/f bị chặn" chmod_denied

# Phần B
rollout_ok() { kubectl -n "$NS" rollout status deploy/web --timeout=90s; }
spec_rd() {
  [ "$(kubectl -n "$NS" get deploy web -o jsonpath='{.spec.template.spec.securityContext.seccompProfile.type}')" = RuntimeDefault ] && \
  ! kubectl -n "$NS" get deploy web -o jsonpath='{.spec.template.spec.containers[*].securityContext.seccompProfile.type}' | grep -q Unconfined
}
live_pods() { kubectl -n "$NS" get pods -l app=web -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.metadata.deletionTimestamp}{"\n"}{end}' | awk 'NF==1{print $1}'; }
pods_filtered() {
  local n=0 p
  for p in $(live_pods); do
    n=$((n+1))
    kubectl -n "$NS" exec "$p" -- grep '^Seccomp:' /proc/1/status | grep -q '2$' || return 1
  done
  [ "$n" -ge 2 ]
}
chk "Deployment web rollout hoàn tất" rollout_ok
chk "Deployment web: pod spec seccompProfile = RuntimeDefault, không còn Unconfined" spec_rd
chk "Mọi pod web đang chạy có Seccomp: 2 (>= 2 pod)" pods_filtered
finish
