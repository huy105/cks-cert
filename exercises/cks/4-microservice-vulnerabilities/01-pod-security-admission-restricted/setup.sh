#!/usr/bin/env bash
set -u
NS=cks-401

kubectl delete ns "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
kubectl create ns "$NS" || exit 1

kubectl apply -n "$NS" -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: web}
spec:
  replicas: 2
  selector: {matchLabels: {app: web}}
  template:
    metadata: {labels: {app: web}}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sleep", "36000"]
        securityContext:
          privileged: true
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: worker}
spec:
  replicas: 2
  selector: {matchLabels: {app: worker}}
  template:
    metadata: {labels: {app: worker}}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sleep", "36000"]
        securityContext:
          capabilities:
            add: ["SYS_TIME"]
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: cache}
spec:
  replicas: 2
  selector: {matchLabels: {app: cache}}
  template:
    metadata: {labels: {app: cache}}
    spec:
      hostNetwork: true
      containers:
      - name: app
        image: busybox:1.36
        command: ["sleep", "36000"]
EOF

for d in web worker cache; do
  kubectl -n "$NS" rollout status deploy/$d --timeout=90s
done
echo "Setup xong: namespace $NS với 3 deployment chưa tuân thủ restricted."
