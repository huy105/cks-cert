#!/usr/bin/env bash
# Verify bài 2-01
set -u
NS=cks-201
AS="system:serviceaccount:$NS:dev-sa"
pass=0; total=0

ok()  { total=$((total+1)); pass=$((pass+1)); echo "[PASS] $1"; }
bad() { total=$((total+1)); echo "[FAIL] $1"; }
cond() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }
yes_() { [ "$(kubectl auth can-i "$@" --as="$AS" -n "$NS" 2>/dev/null)" = "yes" ]; }
no_()  { [ "$(kubectl auth can-i "$@" --as="$AS" -n "$NS" 2>/dev/null)" = "no" ]; }

cond "dev-sa get/list/watch pods"          bash -c "$(declare -f yes_); AS='$AS'; NS=$NS; yes_ get pods && yes_ list pods && yes_ watch pods"
cond "dev-sa get pods/log"                 bash -c "$(declare -f yes_); AS='$AS'; NS=$NS; yes_ get pods/log"
cond "dev-sa get/list configmaps"          bash -c "$(declare -f yes_); AS='$AS'; NS=$NS; yes_ get configmaps && yes_ list configmaps"
cond "dev-sa KHÔNG exec/portforward pods"  bash -c "$(declare -f no_); AS='$AS'; NS=$NS; no_ create pods/exec && no_ create pods/portforward"
cond "dev-sa KHÔNG đọc secrets"            bash -c "$(declare -f no_); AS='$AS'; NS=$NS; no_ get secrets && no_ list secrets"
cond "dev-sa KHÔNG delete/create pods"     bash -c "$(declare -f no_); AS='$AS'; NS=$NS; no_ delete pods && no_ create pods && no_ delete configmaps"
cond "dev-sa không có quyền ở kube-system" bash -c "[ \"\$(kubectl auth can-i list pods --as=$AS -n kube-system 2>/dev/null)\" = no ]"

rules="$(kubectl get role dev-role -n $NS -o jsonpath='{.rules}' 2>/dev/null)"
if [ -n "$rules" ] && ! printf '%s' "$rules" | grep -q '\*'; then ok "Role dev-role tồn tại, không chứa wildcard *"; else bad "Role dev-role không tồn tại hoặc vẫn còn wildcard *"; fi

b="$(kubectl get rolebinding dev-binding -n $NS -o jsonpath='{.roleRef.name}/{.subjects[0].name}' 2>/dev/null)"
if [ "$b" = "dev-role/dev-sa" ]; then ok "RoleBinding dev-binding vẫn trỏ dev-role -> dev-sa"; else bad "RoleBinding dev-binding bị đổi/mất (có: '$b')"; fi

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
