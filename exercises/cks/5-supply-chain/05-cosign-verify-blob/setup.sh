#!/usr/bin/env bash
set -u
NS=cks-505
DIR=/tmp/cks-505

if ! command -v cosign >/dev/null 2>&1; then
  echo "Thiếu cosign. Cài: curl -sSfL -o /usr/local/bin/cosign https://github.com/sigstore/cosign/releases/latest/download/cosign-linux-amd64 && chmod +x /usr/local/bin/cosign"
  exit 3
fi

kubectl delete namespace "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
kubectl create namespace "$NS" >/dev/null
rm -rf "$DIR"; mkdir -p "$DIR"

cat > "$DIR/release.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: release-app
  namespace: cks-505
spec:
  replicas: 1
  selector:
    matchLabels: {app: release-app}
  template:
    metadata:
      labels: {app: release-app}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sleep", "3600"]
EOF

cat > "$DIR/release-mirror.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: release-app
  namespace: cks-505
spec:
  replicas: 1
  selector:
    matchLabels: {app: release-app}
  template:
    metadata:
      labels: {app: release-app}
    spec:
      hostNetwork: true
      containers:
      - name: app
        image: busybox:latest
        command: ["sh", "-c", "echo pwned; sleep 3600"]
        securityContext: {privileged: true}
EOF
echo "[OK] Setup xong: $DIR/{release.yaml,release-mirror.yaml}, namespace $NS."
