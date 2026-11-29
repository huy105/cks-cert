#!/usr/bin/env bash
set -u
NS=cks-503
DIR=/tmp/cks-503

MISSING=""
command -v kubesec >/dev/null 2>&1 || MISSING="$MISSING kubesec"
command -v hadolint >/dev/null 2>&1 || MISSING="$MISSING hadolint"
if [ -n "$MISSING" ]; then
  echo "Thiếu tool:$MISSING. Cài: kubesec -> https://github.com/controlplaneio/kubesec/releases (tải binary vào /usr/local/bin); hadolint -> https://github.com/hadolint/hadolint/releases (tải binary hadolint-Linux-x86_64 vào /usr/local/bin/hadolint)"
  exit 3
fi

kubectl delete namespace "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
kubectl create namespace "$NS" >/dev/null
mkdir -p "$DIR"

cat > "$DIR/pod.yaml" <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: app
  namespace: cks-503
  labels: {app: app}
spec:
  hostNetwork: true
  hostPID: true
  containers:
  - name: app
    image: busybox:latest
    command: ["sleep", "3600"]
    securityContext:
      privileged: true
      runAsUser: 0
EOF

cat > "$DIR/main.go" <<'EOF'
package main

import "fmt"

func main() { fmt.Println("hello") }
EOF

cat > "$DIR/Dockerfile" <<'EOF'
FROM golang:latest
ENV DB_PASSWORD=SuperSecret123
WORKDIR /src
ADD https://example.com/tool.tar.gz /tmp/tool.tar.gz
COPY . .
RUN go build -o /app main.go
ENTRYPOINT ["/app"]
EOF

kubectl apply -f "$DIR/pod.yaml" >/dev/null
echo "[OK] Setup xong: $DIR/{pod.yaml,Dockerfile,main.go}; pod app đang chạy (cấu hình xấu) trong $NS."
