#!/usr/bin/env bash
set -u
NS=cks-308
HELPER=node-helper
command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }

NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
if [ -z "$NODE" ]; then
  NODE=$(kubectl get nodes -l '!node-role.kubernetes.io/control-plane' -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
  [ -z "$NODE" ] && NODE=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
fi
[ -z "$NODE" ] && { echo "[SKIP] no node found"; exit 0; }

ensure_helper() {
  if ! kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1; then
    kubectl -n "$NS" apply -f - >/dev/null <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: $HELPER
spec:
  nodeName: $NODE
  hostPID: true
  hostNetwork: true
  restartPolicy: Never
  tolerations:
  - operator: Exists
  containers:
  - name: h
    image: busybox:1.36
    command: ["sleep","86400"]
    securityContext:
      privileged: true
    volumeMounts:
    - {name: host, mountPath: /host}
  volumes:
  - name: host
    hostPath: {path: /}
EOF
  fi
  kubectl -n "$NS" wait --for=condition=Ready pod/"$HELPER" --timeout=120s >/dev/null 2>&1
}
nx() { kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c "$1"; }

if kubectl get ns "$NS" >/dev/null 2>&1; then
  # helper hết hạn/bị xoá thì tạo lại để vẫn dọn được node
  [ "$(kubectl -n "$NS" get pod "$HELPER" -o jsonpath='{.status.phase}' 2>/dev/null)" = Running ] || kubectl -n "$NS" delete pod "$HELPER" --ignore-not-found >/dev/null 2>&1
  ensure_helper || { echo "[FAIL] node-helper không Ready, chưa dọn được node $NODE"; exit 1; }
  nx 'rm -f /etc/modprobe.d/cks-blacklist.conf /etc/sysctl.d/99-cks-hardening.conf
if [ -f /opt/cks-lab-308/sysctl.orig ]; then
  while read -r kv; do sysctl -q -w "$kv"; done < /opt/cks-lab-308/sysctl.orig
  grep -qx dccp /opt/cks-lab-308/modules.orig || modprobe -r dccp
fi
rm -rf /opt/cks-lab-308; true' >/dev/null 2>&1 \
    || { echo "[FAIL] chưa dọn được node $NODE, chạy lại cleanup.sh"; exit 1; }
fi
kubectl delete ns "$NS" --ignore-not-found --wait=false >/dev/null 2>&1
echo "Cleanup xong ($NS)."
