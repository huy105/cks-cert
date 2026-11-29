#!/usr/bin/env bash
set -u
if ! kubectl api-resources --api-group=admissionregistration.k8s.io 2>/dev/null | grep -q validatingadmissionpolicies; then
  echo "[SKIP] Cluster không hỗ trợ ValidatingAdmissionPolicy."
  exit 3
fi

pass=0; total=0
check() { local d="$1"; shift; total=$((total+1)); if "$@" >/dev/null 2>&1; then pass=$((pass+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }

P=cks403-deploy-guard
B=cks403-deploy-guard-binding

# dry-run server một Deployment: $1=ns $2=replicas $3=image $4=có limits (yes|no)
try_dep() {
  local ns=$1 rep=$2 img=$3 lim=$4 res=""
  [ "$lim" = yes ] && res='resources: {limits: {cpu: 100m, memory: 64Mi}}'
  [ "$lim" = cpu ] && res='resources: {limits: {cpu: 100m}}'
  kubectl -n "$ns" apply --dry-run=server -f - 2>&1 <<EOF
apiVersion: apps/v1
kind: Deployment
metadata: {name: verify-dep}
spec:
  replicas: $rep
  selector: {matchLabels: {app: verify-dep}}
  template:
    metadata: {labels: {app: verify-dep}}
    spec:
      containers:
      - name: c
        image: $img
        $res
EOF
}
denied()  { out=$(try_dep "$@"); echo "$out" | grep -qi "ValidatingAdmissionPolicy\|denied request"; }
allowed() { try_dep "$@" >/dev/null 2>&1; }
msg_has() { out=$(try_dep "$1" "$2" "$3" "$4"); echo "$out" | grep -q "$5"; }

policy_ok() { kubectl get vap $P >/dev/null && \
  [ "$(kubectl get vap $P -o jsonpath='{.spec.failurePolicy}')" = "Fail" ] && \
  [ "$(kubectl get vap $P -o jsonpath='{.spec.validations[*].expression}' | wc -w)" -ge 3 ]; }
binding_ok() { [ "$(kubectl get vapb $B -o jsonpath='{.spec.policyName}')" = "$P" ] && \
  kubectl get vapb $B -o jsonpath='{.spec.validationActions[*]}' | grep -qx "Deny"; }

check "ValidatingAdmissionPolicy $P (failurePolicy Fail, >=3 validations)" policy_ok
check "Binding $B trỏ đúng policy, validationActions=Deny" binding_ok

# đợi policy/binding đồng bộ (tối đa ~30s) trước khi thử hành vi
for i in $(seq 1 10); do
  denied cks-403 5 nginx:1.25-alpine yes && break
  sleep 3
done

check "Deployment replicas=5 bị từ chối" denied cks-403 5 nginx:1.25-alpine yes
check "Deployment không có limits bị từ chối" denied cks-403 1 nginx:1.25-alpine no
check "Deployment chỉ có limits cpu (thiếu memory) bị từ chối" denied cks-403 1 nginx:1.25-alpine cpu
check "Deployment image :latest bị từ chối" denied cks-403 1 nginx:latest yes
check "Message vi phạm hiển thị cho lỗi replicas" msg_has cks-403 5 nginx:1.25-alpine yes "replicas"
check "Deployment hợp lệ (replicas=2, limits, tag cố định) được chấp nhận" allowed cks-403 2 nginx:1.25-alpine yes
check "Namespace cks-403-other không bị ảnh hưởng" allowed cks-403-other 5 nginx:latest no

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
