#!/usr/bin/env bash
# Setup bài 1-02 (idempotent)
set -u
NS=cks-102
PROD=cks-102-prod
DEV=cks-102-dev

for n in "$NS" "$PROD" "$DEV"; do
  kubectl create namespace "$n" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
done
kubectl label namespace "$PROD" env=prod --overwrite >/dev/null
kubectl label namespace "$DEV" env=dev --overwrite >/dev/null

mkpod() { # ns name label image cmd
  cat <<EOF | kubectl apply -n "$1" -f - >/dev/null
apiVersion: v1
kind: Pod
metadata: {name: $2, labels: {app: $3}}
spec:
  containers:
    - {name: c, image: "$4", command: $5}
EOF
}
SLEEP='["sleep","7200"]'

cat <<'EOF' | kubectl apply -n "$NS" -f - >/dev/null
apiVersion: v1
kind: Pod
metadata: {name: api, labels: {app: api}}
spec:
  containers:
    - {name: nginx, image: "nginx:1.25-alpine", ports: [{containerPort: 80}]}
EOF
mkpod "$NS" web web busybox:1.36 "$SLEEP"
mkpod "$PROD" web web busybox:1.36 "$SLEEP"
mkpod "$PROD" batch batch busybox:1.36 "$SLEEP"
mkpod "$DEV" web web busybox:1.36 "$SLEEP"

# Policy hỏng (OR thay vì AND)
cat <<'EOF' | kubectl apply -n "$NS" -f - >/dev/null
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: allow-web}
spec:
  podSelector:
    matchLabels: {app: api}
  policyTypes: [Ingress]
  ingress:
    - from:
        - podSelector:
            matchLabels: {app: web}
        - namespaceSelector:
            matchLabels: {env: prod}
      ports: [{protocol: TCP, port: 80}]
EOF

for n in "$NS" "$PROD" "$DEV"; do
  kubectl -n "$n" wait --for=condition=Ready pod --all --timeout=120s
done
echo "Setup xong. Namespace: $NS, $PROD, $DEV"
