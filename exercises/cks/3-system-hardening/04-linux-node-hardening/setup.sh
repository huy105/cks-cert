#!/usr/bin/env bash
set -u
NS=cks-304
HELPER=node-helper
command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }

NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
if [ -z "$NODE" ]; then
  NODE=$(kubectl get nodes -l '!node-role.kubernetes.io/control-plane' -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
  [ -z "$NODE" ] && NODE=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
fi
[ -z "$NODE" ] && { echo "[SKIP] no node found"; exit 0; }

# image musl: busybox static, được copy lên node để làm daemon lắng nghe cổng 2121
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
    image: busybox:1.36-musl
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

if ! nx 'command -v systemctl >/dev/null && command -v useradd >/dev/null && command -v passwd >/dev/null && systemctl list-units >/dev/null 2>&1'; then
  echo "[SKIP] node $NODE không có systemd/useradd dùng được từ helper"
  exit 0
fi

# dọn trạng thái cũ (idempotent)
nx 'systemctl disable --now cks-legacy-ftp.service >/dev/null 2>&1; systemctl unmask cks-legacy-ftp.service >/dev/null 2>&1; rm -f /etc/systemd/system/cks-legacy-ftp.service; rm -rf /opt/cks-lab-304; userdel -r svc-legacy >/dev/null 2>&1; userdel -r intern >/dev/null 2>&1; true'

# file lab
kubectl -n "$NS" exec "$HELPER" -- sh -c 'mkdir -p /host/opt/cks-lab-304/bin /host/opt/cks-lab-304/pki && cp /bin/busybox /host/opt/cks-lab-304/busybox && chmod 755 /host/opt/cks-lab-304/busybox' || { echo "[FAIL] không tạo được file lab"; exit 1; }
nx 'cd /opt/cks-lab-304
for f in editor legit-su netcat-helper; do cp busybox bin/$f; chmod 4755 bin/$f; done
cp busybox bin/readme-tool; chmod 755 bin/readme-tool
printf "fake-key\n" > pki/apiserver.key; printf "fake-key\n" > pki/etcd.key
printf "fake-crt\n" > pki/ca.crt
chmod 666 pki/*.key; chmod 644 pki/ca.crt; chown 65534:65534 pki/*.key
chown root:root pki/ca.crt bin/*'

# service thừa
nx 'cat > /etc/systemd/system/cks-legacy-ftp.service <<EOF
[Unit]
Description=CKS lab legacy ftp (fake)
[Service]
ExecStart=/opt/cks-lab-304/busybox httpd -f -p 2121 -h /opt/cks-lab-304/pki
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload && systemctl enable --now cks-legacy-ftp.service' >/dev/null 2>&1 || echo "[WARN] không start được cks-legacy-ftp.service"

# users
nx 'useradd -m -s /bin/bash svc-legacy; echo "svc-legacy:Passw0rd!" | chpasswd; useradd -m intern; true' >/dev/null 2>&1

echo "Setup xong. Node: $NODE (lab tại /opt/cks-lab-304)"
echo "Vào node: ssh $NODE  hoặc  kubectl -n $NS exec -it $HELPER -- chroot /host sh"
