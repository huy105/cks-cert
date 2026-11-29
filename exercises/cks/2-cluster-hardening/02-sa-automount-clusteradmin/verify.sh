#!/usr/bin/env bash
# Verify bài 2-02
set -u
NS=cks-202
pass=0; total=0

ok()  { total=$((total+1)); pass=$((pass+1)); echo "[PASS] $1"; }
bad() { total=$((total+1)); echo "[FAIL] $1"; }

# 1. không còn CRB cluster-admin cho app-sa
bound="$(kubectl get clusterrolebinding -o jsonpath='{range .items[*]}{.roleRef.name}{"|"}{range .subjects[*]}{.kind}{"/"}{.namespace}{"/"}{.name}{" "}{end}{"\n"}{end}' 2>/dev/null | grep '^cluster-admin|' | grep -c "ServiceAccount/$NS/app-sa")"
if [ "$bound" = "0" ]; then ok "app-sa không còn được bind cluster-admin"; else bad "app-sa vẫn còn ClusterRoleBinding cluster-admin"; fi

# 2. hành vi: app-sa không có quyền
r="$(kubectl auth can-i '*' '*' --as=system:serviceaccount:$NS:app-sa 2>/dev/null)"
if [ "$r" = "no" ]; then ok "auth can-i '*' '*' as app-sa = no"; else bad "app-sa vẫn là admin (can-i = $r)"; fi

# 3. SA tồn tại và automount=false
a="$(kubectl get sa app-sa -n $NS -o jsonpath='{.automountServiceAccountToken}' 2>/dev/null)"
if [ "$a" = "false" ]; then ok "SA app-sa: automountServiceAccountToken=false"; else bad "SA app-sa: automount='$a' (cần false, SA phải còn tồn tại)"; fi

d="$(kubectl get sa default -n $NS -o jsonpath='{.automountServiceAccountToken}' 2>/dev/null)"
if [ "$d" = "false" ]; then ok "SA default: automountServiceAccountToken=false"; else bad "SA default: automount='$d' (cần false)"; fi

# 4. Deployment vẫn dùng app-sa và sẵn sàng
sa="$(kubectl get deploy web -n $NS -o jsonpath='{.spec.template.spec.serviceAccountName}' 2>/dev/null)"
ready="$(kubectl get deploy web -n $NS -o jsonpath='{.status.readyReplicas}' 2>/dev/null)"
if [ "$sa" = "app-sa" ] && [ "${ready:-0}" = "2" ]; then ok "Deployment web dùng app-sa, 2/2 ready"; else bad "Deployment web: SA='$sa', ready='${ready:-0}' (cần app-sa, 2)"; fi

# 5. Pod đang chạy không có token volume
pods="$(kubectl get pods -n $NS -l app=web --field-selector=status.phase=Running -o jsonpath='{.items[*].metadata.name}' 2>/dev/null)"
withtoken=0; n=0
for p in $pods; do
  n=$((n+1))
  t="$(kubectl get pod "$p" -n $NS -o jsonpath='{.spec.volumes[*].projected.sources[*].serviceAccountToken.path}' 2>/dev/null)"
  [ -n "$t" ] && withtoken=$((withtoken+1))
done
if [ "$n" -ge 2 ] && [ "$withtoken" -eq 0 ]; then ok "Pod web không có projected serviceAccountToken volume"; else bad "$withtoken/$n Pod còn mount token (cần rollout restart?)"; fi

# 6. hành vi thật: thư mục token không tồn tại trong container
p1="$(echo $pods | awk '{print $1}')"
if [ -n "$p1" ] && ! kubectl exec "$p1" -n $NS -- ls /var/run/secrets/kubernetes.io/serviceaccount >/dev/null 2>&1; then
  ok "Trong container không có /var/run/secrets/kubernetes.io/serviceaccount"
else
  bad "Container vẫn truy cập được thư mục token (hoặc không có Pod Running)"
fi

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
