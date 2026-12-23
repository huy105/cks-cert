#!/usr/bin/env bash
set -u
NS=cks-507
DIR=/tmp/cks-507

command -v trivy >/dev/null 2>&1 || { echo "Thiếu trivy. Cài: curl -sSfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sudo sh -s -- -b /usr/local/bin"; exit 3; }

kubectl delete namespace "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
kubectl create namespace "$NS" >/dev/null || { echo "[ERR] không tạo được namespace $NS (cluster/webhook chưa sẵn sàng?), chạy lại setup"; exit 1; }
rm -rf "$DIR"; mkdir -p "$DIR/manifests"

cat > "$DIR/manifests/report.yaml" <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: report
  namespace: cks-507
spec:
  replicas: 1
  selector: {matchLabels: {app: report}}
  template:
    metadata: {labels: {app: report}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
      - name: report
        image: busybox:1.36
        command: ["sleep", "3600"]
        securityContext:
          privileged: true
YAML

cat > "$DIR/manifests/agent.yaml" <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: agent
  namespace: cks-507
spec:
  replicas: 1
  selector: {matchLabels: {app: agent}}
  template:
    metadata: {labels: {app: agent}}
    spec:
      hostNetwork: true
      hostPID: true
      terminationGracePeriodSeconds: 1
      containers:
      - name: agent
        image: busybox:1.36
        command: ["sleep", "3600"]
        securityContext:
          capabilities: {add: ["SYS_ADMIN"]}
        volumeMounts:
        - {name: host, mountPath: /host}
      volumes:
      - name: host
        hostPath: {path: /}
YAML
kubectl apply -f "$DIR/manifests" >/dev/null

# workload cho phần CVE
mk() { # name image [initImage]
  local init=""
  [ -n "${3:-}" ] && init="      initContainers:
      - {name: init, image: \"$3\", command: [\"true\"]}"
  kubectl apply -f - >/dev/null <<YAML
apiVersion: apps/v1
kind: Deployment
metadata: {name: $1, namespace: $NS}
spec:
  replicas: 1
  selector: {matchLabels: {app: $1}}
  template:
    metadata: {labels: {app: $1}}
    spec:
      terminationGracePeriodSeconds: 1
$init
      containers:
      - {name: $1, image: "$2", command: ["sleep", "3600"]}
YAML
}
mk web     nginx:1.25.3-alpine
mk gateway nginx:1.25.2-alpine
mk cache   redis:7.2.1-alpine
mk batch   alpine:3.19.1 alpine:3.18.4

for d in report agent web gateway cache batch; do
  kubectl rollout status "deploy/$d" -n "$NS" --timeout=240s >/dev/null || echo "[WARN] $d chưa Ready"
done
echo "[OK] Setup xong: $DIR/manifests và 6 deployment trong $NS."
