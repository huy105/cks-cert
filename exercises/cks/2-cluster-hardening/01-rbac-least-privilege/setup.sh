#!/usr/bin/env bash
# Setup bài 2-01: Role dev-role thừa quyền (wildcard)
set -u
NS=cks-201

kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f - >/dev/null

kubectl apply -n "$NS" -f - <<'EOF'
apiVersion: v1
kind: ServiceAccount
metadata:
  name: dev-sa
---
apiVersion: v1
kind: Secret
metadata:
  name: db-pass
type: Opaque
stringData:
  password: s3cr3t
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
data:
  mode: dev
---
apiVersion: v1
kind: Pod
metadata:
  name: app
  labels: {app: app}
spec:
  containers:
    - name: nginx
      image: nginx:1.25-alpine
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: dev-role
rules:
  - apiGroups: ["*"]
    resources: ["*"]
    verbs: ["*"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: dev-binding
subjects:
  - kind: ServiceAccount
    name: dev-sa
    namespace: cks-201
roleRef:
  kind: Role
  name: dev-role
  apiGroup: rbac.authorization.k8s.io
EOF

echo "Setup xong: namespace $NS, Role dev-role (wildcard) gắn cho SA dev-sa."
