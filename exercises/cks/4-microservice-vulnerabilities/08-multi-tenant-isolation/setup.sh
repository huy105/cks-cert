#!/usr/bin/env bash
set -u
A=cks-408-a; B=cks-408-b; S=cks-408-shared

kubectl delete ns $A $B $S --ignore-not-found --wait=true >/dev/null 2>&1
for ns in $A $B $S; do kubectl create ns "$ns" || exit 1; done

web() {
  cat <<YAML
apiVersion: apps/v1
kind: Deployment
metadata: {name: web}
spec:
  replicas: $1
  selector: {matchLabels: {app: web}}
  template:
    metadata: {labels: {app: web}}
    spec:
      containers:
      - name: web
        image: nginx:1.25-alpine
        ports: [{containerPort: 80}]
---
apiVersion: v1
kind: Service
metadata: {name: web}
spec:
  selector: {app: web}
  ports: [{port: 80, targetPort: 80}]
YAML
}
web 2 | kubectl apply -n $A -f -
web 1 | kubectl apply -n $B -f -
web 1 | kubectl apply -n $S -f -

for ns in $A $B; do
  kubectl apply -n "$ns" -f - <<'YAML'
apiVersion: v1
kind: Pod
metadata: {name: client, labels: {app: client}}
spec:
  containers:
  - name: client
    image: curlimages/curl
    command: ["sleep", "36000"]
    resources:
      requests: {cpu: 50m, memory: 64Mi}
      limits: {cpu: 100m, memory: 64Mi}
YAML
done

for ns in $A $B $S; do kubectl -n "$ns" rollout status deploy/web --timeout=120s; done
for ns in $A $B; do kubectl -n "$ns" wait pod/client --for=condition=Ready --timeout=120s; done
echo "Setup xong: $A, $B, $S."
