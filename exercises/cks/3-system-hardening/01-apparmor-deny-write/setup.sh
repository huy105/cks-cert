#!/usr/bin/env bash
set -u
NS=cks-301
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

kubectl create ns "$NS" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl annotate ns "$NS" cks-node="$NODE" --overwrite >/dev/null
ensure_helper || { echo "[FAIL] node-helper pod not Ready"; exit 1; }

if ! nx 'command -v apparmor_parser >/dev/null && [ -r /sys/kernel/security/apparmor/profiles ]'; then
  echo "[SKIP] AppArmor not available on node $NODE"
  exit 0
fi

# reset trạng thái cũ
kubectl -n "$NS" delete pod secure-app --ignore-not-found --wait=true >/dev/null 2>&1
nx 'echo -n k8s-deny-write > /sys/kernel/security/apparmor/.remove 2>/dev/null; rm -f /etc/apparmor.d/k8s-deny-write; true'

echo "Setup xong. Node chạy pod: $NODE"
echo "Vào node: ssh $NODE  hoặc  kubectl -n $NS exec -it $HELPER -- chroot /host sh"
