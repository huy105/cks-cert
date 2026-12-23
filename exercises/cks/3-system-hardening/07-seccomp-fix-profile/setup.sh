#!/usr/bin/env bash
set -u
NS=cks-307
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
# namespace mới: đợi serviceaccount default, nếu không tạo pod bị từ chối
for _ in $(seq 1 60); do kubectl -n "$NS" get sa default >/dev/null 2>&1 && break; sleep 1; done
ensure_helper || { echo "[FAIL] node-helper pod not Ready"; exit 1; }

kubectl -n "$NS" delete pod locked-app --ignore-not-found --wait=true >/dev/null 2>&1
nx 'mkdir -p /var/lib/kubelet/seccomp/profiles && cat > /var/lib/kubelet/seccomp/profiles/restrict-fs.json <<EOF
{
  "defaultAction": "SCMP_ACT_ERRNO",
  "syscalls": [
    { "names": ["mkdir"], "action": "SCMP_ACT_ALLOW" },
    { "names": ["symlink", "symlinkat"], "action": "SCMP_ACT_DENY" },
  ]
}
EOF' || { echo "[SKIP] không ghi được /var/lib/kubelet/seccomp trên node $NODE"; exit 0; }

kubectl -n "$NS" apply -f - >/dev/null <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: locked-app
  labels: {app: locked-app}
spec:
  nodeName: $NODE
  securityContext:
    seccompProfile:
      type: Localhost
      localhostProfile: restrict-fs.json
  containers:
  - name: app
    image: busybox:1.36
    command: ["sh","-c","while true; do date > /tmp/heartbeat; sleep 5; done"]
EOF

echo "Setup xong. Node chạy pod: $NODE (pod locked-app đang lỗi - đó là đề bài)"
echo "Vào node: ssh $NODE  hoặc  kubectl -n $NS exec -it $HELPER -- chroot /host sh"
