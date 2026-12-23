#!/usr/bin/env bash
set -u
A=cks-408-a; B=cks-408-b; S=cks-408-shared
pass=0; total=0
check() { local d="$1"; shift; total=$((total+1)); if "$@" >/dev/null 2>&1; then pass=$((pass+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }

q() { kubectl -n $A get resourcequota tenant-quota -o jsonpath="{.spec.hard.$1}"; }
quota_ok() {
  [ "$(q 'requests\.cpu')" = "500m" ] && [ "$(q 'requests\.memory')" = "512Mi" ] && \
  [ "$(q 'limits\.cpu')" = "1" ] && [ "$(q 'limits\.memory')" = "1Gi" ] && [ "$(q pods)" = "5" ]
}
# $1 = resources (flow YAML) hoặc rỗng
try_pod() {
  kubectl -n $A create --dry-run=server -f - -o jsonpath='{.spec.containers[0].resources.requests.cpu},{.spec.containers[0].resources.requests.memory},{.spec.containers[0].resources.limits.cpu},{.spec.containers[0].resources.limits.memory}' 2>&1 <<YAML
apiVersion: v1
kind: Pod
metadata: {name: verify-pod}
spec:
  containers:
  - name: app
    image: busybox:1.36
    $1
YAML
}
defaults_ok() { [ "$(try_pod '')" = "50m,64Mi,200m,128Mi" ]; }
max_enforced() { out=$(try_pod 'resources: {requests: {cpu: 10m, memory: 16Mi}, limits: {cpu: 600m, memory: 64Mi}}'); echo "$out" | grep -qi "maximum cpu"; }
quota_enforced() { out=$(try_pod 'resources: {requests: {cpu: 500m, memory: 16Mi}, limits: {cpu: 500m, memory: 64Mi}}'); echo "$out" | grep -qi "exceeded quota"; }

web_has_resources() {
  kubectl -n $A rollout status deploy/web --timeout=60s || return 1
  rows=$(kubectl -n $A get pod -l app=web -o jsonpath='{range .items[*]}{.metadata.deletionTimestamp}{"|"}{.spec.containers[0].resources.requests.cpu},{.spec.containers[0].resources.limits.memory}{"\n"}{end}' | grep '^|')
  [ "$(echo "$rows" | grep -c '^|50m,128Mi$')" = 2 ] && [ "$(echo "$rows" | wc -l)" = 2 ]
}
deploy_untouched() {
  [ -z "$(kubectl -n $A get deploy web -o jsonpath='{.spec.template.spec.containers[0].resources.requests}{.spec.template.spec.containers[0].resources.limits}')" ]
}

# $1=ns nguồn $2=URL
get() { kubectl -n "$1" exec client -- curl -sf -m 4 -o /dev/null "$2"; }
alive() { kubectl -n "$1" exec client -- true; }
reach() { get "$1" "$2"; }
blocked() { alive "$1" && ! get "$1" "$2"; }
ip_of() { kubectl -n "$1" get svc web -o jsonpath='{.spec.clusterIP}'; }

# đợi quota controller tính xong usage (tối đa ~30s) nếu quota đã tạo
if kubectl -n $A get resourcequota tenant-quota >/dev/null 2>&1; then
  for _ in $(seq 1 15); do [ -n "$(kubectl -n $A get resourcequota tenant-quota -o jsonpath='{.status.used}')" ] && break; sleep 2; done
fi

check "ResourceQuota tenant-quota đúng giá trị" quota_ok
check "Pod không khai báo resources nhận default từ LimitRange" defaults_ok
check "Pod vượt max CPU bị từ chối" max_enforced
check "Pod vượt quota bị từ chối" quota_enforced
check "2 pod web của $A đã có requests/limits mặc định" web_has_resources
check "Deployment web không bị sửa resources" deploy_untouched

# NetworkPolicy cần vài giây để CNI áp dụng
sleep 3
check "a -> web cùng namespace (theo DNS) OK" reach $A http://web
check "b -> web cùng namespace (theo DNS) OK" reach $B http://web
# dùng ClusterIP để kết quả bị chặn không phụ thuộc DNS
check "a -> b bị chặn" blocked $A "http://$(ip_of $B)"
check "b -> a bị chặn" blocked $B "http://$(ip_of $A)"
check "a -> shared bị chặn (egress)" blocked $A "http://$(ip_of $S)"
check "b -> shared bị chặn (egress)" blocked $B "http://$(ip_of $S)"
# pod ngoài tenant không được vào a/b (ingress)
ingress_blocked() {
  kubectl -n $S exec deploy/web -- true || return 1
  ! kubectl -n $S exec deploy/web -- wget -q -T 4 -O /dev/null "http://$(ip_of "$1")"
}
check "shared -> a bị chặn (ingress)" ingress_blocked $A
check "shared -> b bị chặn (ingress)" ingress_blocked $B

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
