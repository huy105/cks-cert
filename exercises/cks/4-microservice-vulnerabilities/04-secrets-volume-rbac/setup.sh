#!/usr/bin/env bash
set -u
NS=cks-404

kubectl get ns "$NS" >/dev/null 2>&1 || kubectl create ns "$NS" || exit 1
rm -rf /tmp/cks-404
mkdir -p /tmp/cks-404

TOKEN="tok-$RANDOM$RANDOM-$RANDOM"

kubectl -n "$NS" create secret generic db-cred \
  --from-literal=user=admin --from-literal=pass='S3cr3t-P@ss' \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$NS" create secret generic legacy-token \
  --from-literal=token="$TOKEN" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl -n "$NS" create serviceaccount reader --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -n "$NS" -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata: {name: reader-role}
rules:
- apiGroups: [""]
  resources: ["secrets"]
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata: {name: reader-rb}
subjects:
- {kind: ServiceAccount, name: reader, namespace: cks-404}
roleRef: {apiGroup: rbac.authorization.k8s.io, kind: Role, name: reader-role}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: app}
spec:
  replicas: 1
  selector: {matchLabels: {app: app}}
  template:
    metadata: {labels: {app: app}}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sleep", "36000"]
        env:
        - name: DB_USER
          valueFrom: {secretKeyRef: {name: db-cred, key: user}}
        - name: DB_PASS
          valueFrom: {secretKeyRef: {name: db-cred, key: pass}}
EOF

kubectl -n "$NS" rollout status deploy/app --timeout=90s
echo "Setup xong: namespace $NS."
