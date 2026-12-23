#!/usr/bin/env bash
# Bài 6-07 setup: sinh audit.log giả lập (cố định) + RBAC quá rộng. KHÔNG đụng apiserver.
set -u
NS=cks-607
D=/root/cks-607
command -v kubectl >/dev/null 2>&1 || { echo "[MISSING] kubectl"; exit 3; }
mkdir -p $D
rm -f /root/cks-607/*.txt

kubectl create ns $NS --dry-run=client -o yaml | kubectl apply -f - >/dev/null || { echo "[ERROR] Không tạo được namespace $NS, chạy lại setup"; exit 1; }
cat <<YAML | kubectl apply -f - >/dev/null
apiVersion: v1
kind: ServiceAccount
metadata: {name: ci-runner, namespace: $NS}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata: {name: ci-runner, namespace: $NS}
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["get", "list", "watch"]
- apiGroups: [""]
  resources: ["secrets"]
  verbs: ["get", "list", "delete"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata: {name: ci-runner, namespace: $NS}
roleRef: {apiGroup: rbac.authorization.k8s.io, kind: Role, name: ci-runner}
subjects:
- {kind: ServiceAccount, name: ci-runner, namespace: $NS}
YAML

N=0
: > $D/audit.log
# ev <time> <user> <ip> <verb> <resource> <name|-> <subresource|-> <code> [namespace]
ev(){
  N=$((N+1))
  local ns=${9:-$NS} sub="" uri name=""
  uri="/api/v1/namespaces/$ns/$5"
  if [ "$6" != "-" ]; then uri="$uri/$6"; name=",\"name\":\"$6\""; fi
  if [ "$7" != "-" ]; then sub=",\"subresource\":\"$7\""; uri="$uri/$7"; fi
  [ "$7" = "exec" ] && uri="$uri?command=sh&stdin=true&stdout=true&tty=true"
  printf '{"kind":"Event","apiVersion":"audit.k8s.io/v1","level":"Metadata","auditID":"7c1e0a3b-%04d","stage":"ResponseComplete","requestURI":"%s","verb":"%s","user":{"username":"%s","groups":["system:authenticated"]},"sourceIPs":["%s"],"objectRef":{"resource":"%s","namespace":"%s"%s,"apiVersion":"v1"%s},"responseStatus":{"code":%s},"requestReceivedTimestamp":"2026-03-14T%s.000000Z"}\n' \
    "$N" "$uri" "$4" "$2" "$3" "$5" "$ns" "$name" "$sub" "$8" "$1" >> $D/audit.log
}
CI=system:serviceaccount:$NS:ci-runner
AP=system:serviceaccount:$NS:app
ev 08:00:01 kubernetes-admin 10.0.0.10 list secrets - - 200
ev 08:02:11 $AP 10.244.0.15 get secrets app-config - 200
ev 08:05:40 $CI 10.244.0.23 list pods - - 200
ev 08:11:02 dev-bob 192.168.10.21 get secrets db-credentials - 403
ev 08:11:09 dev-bob 192.168.10.21 list pods - - 200
ev 08:30:00 $AP 10.244.0.15 get secrets app-config - 200
ev 09:01:13 kubernetes-admin 10.0.0.10 get secrets db-credentials - 200 staging
ev 09:14:52 dev-mallory 203.0.113.45 get secrets db-credentials - 200
ev 09:20:05 dev-bob 192.168.10.21 delete secrets api-token - 403
ev 09:31:44 kubernetes-admin 10.0.0.10 delete secrets old-token - 200
ev 09:45:00 $AP 10.244.0.15 get secrets app-config - 200
ev 10:02:17 $CI 198.51.100.7 delete secrets api-token - 200
ev 10:05:33 dev-bob 192.168.10.21 create pods payment-api-6f9c exec 403
ev 10:12:08 sre-alice 10.0.0.31 get pods payment-api-6f9c - 200
ev 10:20:41 kubernetes-admin 10.0.0.10 create pods web-7d4b9 exec 101
ev 10:48:19 dev-eve 172.16.5.99 get pods payment-api-6f9c exec 101
ev 10:50:02 $AP 10.244.0.15 get secrets app-config - 200
ev 11:00:00 $CI 10.244.0.23 list pods - - 200
ev 11:07:27 sre-alice 10.0.0.31 get pods payment-api-6f9c log 200

echo "[OK] Đã tạo $D/audit.log ($N sự kiện) và ServiceAccount/Role trong $NS."
