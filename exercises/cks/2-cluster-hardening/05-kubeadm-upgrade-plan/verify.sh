#!/usr/bin/env bash
# Verify bài 2-05
set -u
D=/tmp/cks-205
A="$D/answers.env"
pass=0; total=0

ok()  { total=$((total+1)); pass=$((pass+1)); echo "[PASS] $1"; }
bad() { total=$((total+1)); echo "[FAIL] $1"; }

if [ ! -f "$A" ]; then
  echo "[SKIP] Không thấy $A - chạy setup.sh trước."
  echo "SCORE 0/0"
  exit 1
fi

val() { grep -E "^$1=" "$A" | head -1 | cut -d= -f2- | tr -d ' \r"'"'"; }
norm() { echo "$1" | sed 's/^v//'; }

# plan.txt
if [ -s "$D/plan.txt" ] && grep -qiE 'upgrade|kubeadm|COMPONENT' "$D/plan.txt"; then ok "plan.txt có output của kubeadm upgrade plan"; else bad "plan.txt trống hoặc không phải output upgrade plan"; fi

# CP_VERSION
real="$(kubectl version 2>/dev/null | awk '/Server Version/{print $3}')"
[ -n "$(val CP_VERSION)" ] && [ "$(norm "$(val CP_VERSION)")" = "$(norm "$real")" ] && ok "CP_VERSION đúng ($real)" || bad "CP_VERSION sai (có '$(val CP_VERSION)', thực tế '$real')"

# KUBEADM_VERSION
kv="$(kubeadm version -o short 2>/dev/null)"
[ -n "$(val KUBEADM_VERSION)" ] && [ "$(norm "$(val KUBEADM_VERSION)")" = "$(norm "$kv")" ] && ok "KUBEADM_VERSION đúng ($kv)" || bad "KUBEADM_VERSION sai (có '$(val KUBEADM_VERSION)', thực tế '$kv')"

# NODE_COUNT
nc="$(kubectl get nodes --no-headers 2>/dev/null | wc -l | tr -d ' ')"
[ "$(val NODE_COUNT)" = "$nc" ] && ok "NODE_COUNT đúng ($nc)" || bad "NODE_COUNT sai (có '$(val NODE_COUNT)', thực tế $nc)"

# TARGET_VERSION
t="$(val TARGET_VERSION)"
if [ -z "$t" ]; then
  bad "TARGET_VERSION để trống"
elif [ "$t" = "none" ]; then
  grep -qiE 'up to date|latest|no upgrade|already' "$D/plan.txt" 2>/dev/null && ok "TARGET_VERSION=none khớp plan (đã mới nhất)" || bad "TARGET_VERSION=none nhưng plan.txt không nói cụm đã mới nhất"
else
  grep -qF "$(norm "$t")" "$D/plan.txt" 2>/dev/null && ok "TARGET_VERSION ($t) có trong plan.txt" || bad "TARGET_VERSION ($t) không xuất hiện trong plan.txt"
fi

# SKIP_MINOR
[ "$(val SKIP_MINOR | tr 'A-Z' 'a-z')" = "no" ] && ok "SKIP_MINOR=no (chỉ nâng từng minor)" || bad "SKIP_MINOR sai (có '$(val SKIP_MINOR)')"

# thứ tự
cp_o="$(val CP_ORDER | tr 'a-z' 'A-Z')"
[ "$cp_o" = "B,C,D,A,E,F,G" ] && ok "CP_ORDER đúng" || bad "CP_ORDER sai (có '$cp_o')"
wk_o="$(val WORKER_ORDER | tr 'a-z' 'A-Z')"
[ "$wk_o" = "B,H,A,E,F,G" ] && ok "WORKER_ORDER đúng" || bad "WORKER_ORDER sai (có '$wk_o')"

# không nâng thật, không cordon
init="$(cat "$D/.initial_version" 2>/dev/null)"
[ -n "$init" ] && [ "$(norm "$init")" = "$(norm "$real")" ] && ok "Version cụm không đổi ($real) - chưa nâng thật" || bad "Version cụm thay đổi so với lúc setup ('$init' -> '$real')"

if kubectl get nodes -o jsonpath='{.items[*].spec.unschedulable}' 2>/dev/null | grep -q true; then
  bad "Có node đang bị cordon/drain (đề yêu cầu không drain)"
else
  ok "Không có node bị cordon"
fi

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
