#!/usr/bin/env bash
set -u
NS=cks-305
HELPER=node-helper
command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }

NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
if [ -n "$NODE" ]; then
  # Ubuntu 24.04 chạy runc dưới profile "runc": profile của thí sinh thường thiếu quyền nhận signal
  # từ runc nên pod kẹt Terminating (DENIED operation="signal"). Bổ sung rule + nạp lại trước khi xoá pod.
  if kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1; then
    kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c 'f=/etc/apparmor.d/k8s-no-net; [ -f "$f" ] && ! grep -q "signal" "$f" && sed -i "/^profile k8s-no-net/a\\  signal (receive) peer=runc," "$f" && apparmor_parser -r -q "$f"; true' >/dev/null 2>&1
  fi
  kubectl -n "$NS" delete pod broken-app verify-ctl --ignore-not-found --wait=true --timeout=90s >/dev/null 2>&1
  if kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1; then
    kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c 'echo -n k8s-no-net > /sys/kernel/security/apparmor/.remove 2>/dev/null; echo -n k8s-no-network > /sys/kernel/security/apparmor/.remove 2>/dev/null; rm -f /etc/apparmor.d/k8s-no-net; true' >/dev/null 2>&1
  else
    echo "[WARN] node-helper không còn; tự xoá /etc/apparmor.d/k8s-no-net trên node $NODE nếu có"
  fi
fi
rm -rf "$HOME/cks-305"
kubectl delete ns "$NS" --ignore-not-found --wait=false >/dev/null 2>&1
echo "Cleanup xong ($NS)."
