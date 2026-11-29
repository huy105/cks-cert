#!/usr/bin/env bash
set -u
NS=cks-304
HELPER=node-helper
command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }

NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
if [ -n "$NODE" ]; then
  if kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1; then
    kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c 'systemctl disable --now cks-legacy-ftp.service >/dev/null 2>&1; systemctl unmask cks-legacy-ftp.service >/dev/null 2>&1; rm -f /etc/systemd/system/cks-legacy-ftp.service /etc/systemd/system/multi-user.target.wants/cks-legacy-ftp.service; systemctl daemon-reload >/dev/null 2>&1; userdel -r svc-legacy >/dev/null 2>&1; userdel -r intern >/dev/null 2>&1; rm -rf /opt/cks-lab-304; true' >/dev/null 2>&1
  else
    echo "[WARN] node-helper không còn; tự dọn trên node $NODE: service cks-legacy-ftp, user svc-legacy/intern, /opt/cks-lab-304"
  fi
fi
kubectl delete ns "$NS" --ignore-not-found --wait=false >/dev/null 2>&1
echo "Cleanup xong ($NS)."
