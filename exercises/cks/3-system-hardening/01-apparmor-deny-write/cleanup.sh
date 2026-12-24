#!/usr/bin/env bash
set -u
NS=cks-301
HELPER=node-helper
command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }

NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
if [ -n "$NODE" ]; then
  # Ubuntu 24.04 chạy runc dưới profile "runc": profile của thí sinh thường thiếu quyền nhận signal
  # từ runc nên pod kẹt Terminating (DENIED operation="signal"). Bổ sung rule + nạp lại trước khi xoá pod.
  if kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1; then
    kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c 'f=/etc/apparmor.d/k8s-deny-write; [ -f "$f" ] && ! grep -q "signal" "$f" && sed -i "/^profile k8s-deny-write/a\\  signal (receive) peer=runc," "$f" && apparmor_parser -r -q "$f"; true' >/dev/null 2>&1
  fi
  kubectl -n "$NS" delete pod secure-app --ignore-not-found --wait=true --timeout=90s >/dev/null 2>&1
  if kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1; then
    kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c 'echo -n k8s-deny-write > /sys/kernel/security/apparmor/.remove 2>/dev/null; rm -f /etc/apparmor.d/k8s-deny-write; true' >/dev/null 2>&1
  else
    echo "[WARN] node-helper không còn; tự xoá /etc/apparmor.d/k8s-deny-write trên node $NODE nếu có"
  fi
fi
kubectl delete ns "$NS" --ignore-not-found --wait=false >/dev/null 2>&1
echo "Cleanup xong ($NS)."
