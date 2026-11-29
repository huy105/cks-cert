#!/usr/bin/env bash
set -u
NS=cks-305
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

kubectl -n "$NS" delete pod broken-app verify-ctl --ignore-not-found --wait=true >/dev/null 2>&1
nx 'echo -n k8s-no-net > /sys/kernel/security/apparmor/.remove 2>/dev/null; echo -n k8s-no-network > /sys/kernel/security/apparmor/.remove 2>/dev/null; true'

# profile hỏng: sai tên profile + thiếu dấu phẩy
kubectl -n "$NS" exec -i "$HELPER" -- chroot /host sh -c 'cat > /etc/apparmor.d/k8s-no-net' >/dev/null <<'EOF'
#include <tunables/global>
profile k8s-no-network flags=(attach_disconnected) {
  #include <abstractions/base>
  file,
  network,
  capability,
  deny network inet stream
  deny network inet6 stream,
}
EOF

mkdir -p "$HOME/cks-305"
cat > "$HOME/cks-305/broken-app.yaml" <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: broken-app
  namespace: $NS
spec:
  nodeName: $NODE
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep","3600"]
    securityContext:
      appArmorProfile:
        type: Localhost
        localhostProfile: k8s-no-net
EOF
kubectl apply -f "$HOME/cks-305/broken-app.yaml" >/dev/null

echo "Setup xong. Node: $NODE. Manifest pod: $HOME/cks-305/broken-app.yaml"
echo "Vào node: ssh $NODE  hoặc  kubectl -n $NS exec -it $HELPER -- chroot /host sh"
