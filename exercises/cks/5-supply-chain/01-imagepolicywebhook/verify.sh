#!/usr/bin/env bash
set -u
NS=cks-501
MANIFEST=/etc/kubernetes/manifests/kube-apiserver.yaml
CFG=/etc/kubernetes/admission/admission-config.yaml
PASS=0; TOTAL=0
ok()   { TOTAL=$((TOTAL+1)); PASS=$((PASS+1)); echo "[PASS] $1"; }
fail() { TOTAL=$((TOTAL+1)); echo "[FAIL] $1"; }

if [ ! -f "$MANIFEST" ]; then
  echo "[SKIP] Không phải control-plane node (thiếu $MANIFEST)."
  exit 0
fi

# 1. defaultAllow false
if grep -Eq '^\s*defaultAllow:\s*false\s*$' "$CFG" 2>/dev/null; then ok "defaultAllow: false"; else fail "admission-config.yaml chưa có defaultAllow: false"; fi

# 2. plugin bật, giữ NodeRestriction
PLUG=$(grep -E -- '--enable-admission-plugins=' "$MANIFEST" | head -1)
if echo "$PLUG" | grep -q ImagePolicyWebhook && echo "$PLUG" | grep -q NodeRestriction; then ok "--enable-admission-plugins có NodeRestriction và ImagePolicyWebhook"; else fail "enable-admission-plugins thiếu ImagePolicyWebhook hoặc NodeRestriction"; fi

# 3. admission-control-config-file
if grep -Eq -- '--admission-control-config-file=/etc/kubernetes/admission/admission-config.yaml' "$MANIFEST"; then ok "--admission-control-config-file đúng"; else fail "thiếu/sai --admission-control-config-file"; fi

# 4. volume + volumeMount
if grep -q 'mountPath: /etc/kubernetes/admission' "$MANIFEST" && grep -Eq 'path: /etc/kubernetes/admission\s*$' "$MANIFEST"; then ok "có volumeMount + hostPath /etc/kubernetes/admission"; else fail "thiếu volumeMount/hostPath cho /etc/kubernetes/admission"; fi

# 5. apiserver healthy
HEALTHY=0
for _ in $(seq 1 30); do
  if kubectl get --raw /readyz >/dev/null 2>&1; then HEALTHY=1; break; fi
  sleep 4
done
if [ $HEALTHY -eq 1 ]; then ok "kube-apiserver ready"; else fail "kube-apiserver không ready"; fi

# 6. hành vi: pod mới bị ImagePolicyWebhook từ chối (fail-closed)
if [ $HEALTHY -eq 1 ]; then
  OUT=$(kubectl run verify-ipw -n "$NS" --image=busybox:1.36 --restart=Never --dry-run=server 2>&1)
  if echo "$OUT" | grep -qiE 'image ?policy ?webhook|imagepolicywebhook'; then
    ok "tạo pod bị ImagePolicyWebhook từ chối khi backend không khả dụng"
  else
    fail "pod vẫn được tạo hoặc lỗi khác: $(echo "$OUT" | head -1)"
  fi
else
  fail "bỏ qua test hành vi vì apiserver down"
fi

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
