#!/usr/bin/env bash
set -u
NS=cks-306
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
# namespace mới: đợi serviceaccount default, nếu không tạo pod bị từ chối
for _ in $(seq 1 60); do kubectl -n "$NS" get sa default >/dev/null 2>&1 && break; sleep 1; done
ensure_helper || { echo "[FAIL] node-helper pod not Ready"; exit 1; }

nx 'command -v systemctl >/dev/null && command -v ss >/dev/null && systemctl list-units >/dev/null 2>&1' \
  || { echo "[SKIP] node $NODE cần systemd và ss"; exit 0; }

UNIT=node-metrics-agent.service
BIN=/usr/local/sbin/kworkerd
PORT=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-port}' 2>/dev/null)
nx "systemctl disable --now $UNIT >/dev/null 2>&1; systemctl unmask $UNIT >/dev/null 2>&1; rm -f /etc/systemd/system/$UNIT $BIN; rm -rf /opt/cks-lab-306; systemctl daemon-reload; true" >/dev/null 2>&1
if [ -z "$PORT" ]; then
  ports=(1337 4444 5555 9999 31337)
  PORT=${ports[$((RANDOM % ${#ports[@]}))]}
fi
nx "ss -Hltn 'sport = :$PORT' | grep -q ." 2>/dev/null && { echo "[FAIL] port $PORT đã có process khác dùng trên node"; exit 1; }
kubectl annotate ns "$NS" cks-port="$PORT" --overwrite >/dev/null

# binary vô hại: busybox static (musl) đổi tên, chỉ serve 1 thư mục rỗng trên 127.0.0.1
kubectl -n "$NS" exec "$HELPER" -- sh -c "mkdir -p /host/opt/cks-lab-306/www /host/usr/local/sbin && cp /bin/busybox /host$BIN && chmod 755 /host$BIN" \
  || { echo "[FAIL] không copy được binary lên node"; exit 1; }
nx "cat > /etc/systemd/system/$UNIT <<EOF
[Unit]
Description=Node metrics agent
[Service]
ExecStart=@$BIN busybox httpd -f -p 127.0.0.1:$PORT -h /opt/cks-lab-306/www
Restart=always
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload && systemctl enable --now $UNIT" >/dev/null 2>&1 || { echo "[FAIL] không start được service lab"; exit 1; }

echo "Setup xong. Node: $NODE"
echo "Vào node: ssh $NODE  hoặc  kubectl -n $NS exec -it $HELPER -- chroot /host sh"
