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

kubectl create ns "$NS" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl annotate ns "$NS" cks-node="$NODE" --overwrite >/dev/null
# namespace mới: đợi serviceaccount default, nếu không tạo pod bị từ chối
for _ in $(seq 1 60); do kubectl -n "$NS" get sa default >/dev/null 2>&1 && break; sleep 1; done
ensure_helper || { echo "[FAIL] node-helper pod not Ready"; exit 1; }

nx 'command -v modprobe >/dev/null && command -v sysctl >/dev/null' || { echo "[SKIP] node $NODE thiếu modprobe/sysctl"; exit 0; }

# lưu giá trị gốc 1 lần duy nhất để cleanup trả lại
nx 'mkdir -p /opt/cks-lab-308
if [ ! -f /opt/cks-lab-308/sysctl.orig ]; then
  for k in net.ipv4.conf.all.accept_redirects net.ipv4.conf.default.accept_redirects net.ipv4.conf.all.send_redirects net.ipv4.conf.all.log_martians kernel.kptr_restrict fs.suid_dumpable; do
    echo "$k=$(sysctl -n $k)"
  done > /opt/cks-lab-308/sysctl.orig
  for m in dccp; do grep -q "^$m " /proc/modules && echo $m; done > /opt/cks-lab-308/modules.orig
fi
true' || { echo "[FAIL] không lưu được trạng thái gốc"; exit 1; }

# trạng thái "chưa harden"
nx 'rm -f /etc/modprobe.d/cks-blacklist.conf /etc/sysctl.d/99-cks-hardening.conf
# chỉ load dccp: sctp một khi đã load trên node k8s thì không gỡ được tới khi reboot
modprobe dccp
sysctl -q -w net.ipv4.conf.all.accept_redirects=1 net.ipv4.conf.default.accept_redirects=1 net.ipv4.conf.all.send_redirects=1 net.ipv4.conf.all.log_martians=0 kernel.kptr_restrict=0 fs.suid_dumpable=2
true' >/dev/null 2>&1

echo "Setup xong. Node: $NODE"
echo "Vào node: ssh $NODE  hoặc  kubectl -n $NS exec -it $HELPER -- chroot /host sh"
