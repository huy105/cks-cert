#!/usr/bin/env bash
# Setup bài 2-02: SA app-sa có cluster-admin + automount token
set -u
NS=cks-202

kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f - >/dev/null

kubectl apply -n "$NS" -f - <<'EOF'
apiVersion: v1
kind: ServiceAccount
metadata:
  name: app-sa
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 2
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      serviceAccountName: app-sa
      containers:
        - name: nginx
          image: nginx:1.25-alpine
EOF

kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: cks202-app-admin
subjects:
  - kind: ServiceAccount
    name: app-sa
    namespace: cks-202
roleRef:
  kind: ClusterRole
  name: cluster-admin
  apiGroup: rbac.authorization.k8s.io
EOF

kubectl rollout status deployment web -n "$NS" --timeout=120s
echo "Setup xong: namespace $NS, SA app-sa đang là cluster-admin."
