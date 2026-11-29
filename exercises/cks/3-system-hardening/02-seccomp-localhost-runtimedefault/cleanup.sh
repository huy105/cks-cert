#!/usr/bin/env bash
set -u
NS=cks-302
HELPER=node-helper
command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }

NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
if [ -n "$NODE" ]; then
  kubectl -n "$NS" delete pod seccomp-app --ignore-not-found --wait=true >/dev/null 2>&1
  if kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1; then
    kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c 'rm -f /var/lib/kubelet/seccomp/profiles/deny-chmod.json; true' >/dev/null 2>&1
  else
    echo "[WARN] node-helper không còn; tự xoá /var/lib/kubelet/seccomp/profiles/deny-chmod.json trên node $NODE nếu có"
  fi
fi
kubectl delete ns "$NS" --ignore-not-found --wait=false >/dev/null 2>&1
echo "Cleanup xong ($NS)."
