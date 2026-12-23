#!/usr/bin/env bash
set -u
NS=cks-309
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

nx 'command -v jq >/dev/null' || { echo "Thiếu jq trên node $NODE: apt-get install -y jq"; exit 3; }

# chỉ tạo file giả lập trong /opt/cks-lab-309, KHÔNG cài docker
nx 'rm -rf /opt/cks-lab-309 && mkdir -p /opt/cks-lab-309/etc/docker /opt/cks-lab-309/systemd
cd /opt/cks-lab-309
cat > etc/docker/daemon.json <<EOF
{
  "hosts": ["unix:///var/run/docker.sock", "tcp://0.0.0.0:2375"],
  "group": "docker",
  "icc": true,
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m" }
}
EOF
cat > systemd/docker.service <<EOF
[Unit]
Description=Docker Application Container Engine (mock)
Requires=docker.socket
After=network-online.target docker.socket containerd.service

[Service]
Type=notify
ExecStart=/usr/bin/dockerd -H fd:// -H tcp://0.0.0.0:2375 --containerd=/run/containerd/containerd.sock
Restart=always

[Install]
WantedBy=multi-user.target
EOF
cat > systemd/docker.socket <<EOF
[Unit]
Description=Docker Socket for the API (mock)

[Socket]
ListenStream=/run/docker.sock
SocketMode=0666
SocketUser=root
SocketGroup=docker

[Install]
WantedBy=sockets.target
EOF
cat > etc/group <<EOF
root:x:0:
sudo:x:27:ops-admin
developer:x:1001:
docker:x:999:ci-runner,developer,ops-admin
EOF
chown -R root:root . && chmod 644 etc/group systemd/* && chmod 666 etc/docker/daemon.json' \
  || { echo "[FAIL] không tạo được file lab"; exit 1; }

echo "Setup xong. Node: $NODE (lab tại /opt/cks-lab-309)"
echo "Vào node: ssh $NODE  hoặc  kubectl -n $NS exec -it $HELPER -- chroot /host sh"
