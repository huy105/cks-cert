#!/usr/bin/env bash
set -u
NS=cks-504
DIR=/tmp/cks-504
SBOM=$DIR/sbom.cdx.json
PASS=0; TOTAL=0
ok()   { TOTAL=$((TOTAL+1)); PASS=$((PASS+1)); echo "[PASS] $1"; }
fail() { TOTAL=$((TOTAL+1)); echo "[FAIL] $1"; }

# 1. SBOM
if [ -s "$SBOM" ] && grep -Eq '"bomFormat"\s*:\s*"CycloneDX"' "$SBOM" && grep -qi nginx "$SBOM"; then ok "SBOM CycloneDX của image nginx tồn tại"; else fail "$SBOM thiếu hoặc không phải CycloneDX của nginx"; fi

# 2. musl version
VER=$(head -1 "$DIR/musl-version.txt" 2>/dev/null | tr -d '[:space:]')
if [ -z "$VER" ]; then
  fail "chưa có $DIR/musl-version.txt"
elif command -v jq >/dev/null 2>&1; then
  if jq -r '.components[]? | select(.name=="musl") | .version' "$SBOM" 2>/dev/null | grep -Fxq "$VER"; then ok "musl version '$VER' khớp SBOM"; else fail "musl version '$VER' không khớp component musl trong SBOM"; fi
else
  if grep -Fq "\"$VER\"" "$SBOM" && grep -q '"musl"' "$SBOM"; then ok "musl version '$VER' có trong SBOM (không có jq: kiểm tra gần đúng)"; else fail "musl version '$VER' không thấy trong SBOM"; fi
fi

# 3. deployment pin digest
IMG=$(kubectl get deploy legacy -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null)
if echo "$IMG" | grep -Eq '^(docker\.io/library/)?nginx@sha256:[0-9a-f]{64}$'; then ok "deployment legacy pin digest: $IMG"; else fail "deployment legacy image='$IMG' chưa là nginx@sha256:<64 hex>"; fi

# 4. rollout ready
if kubectl rollout status deploy/legacy -n "$NS" --timeout=90s >/dev/null 2>&1; then ok "deployment legacy rollout xong"; else fail "deployment legacy chưa Ready"; fi

# 5. digest đúng với tag nginx:1.25-alpine
kubectl run verify-ref -n "$NS" --image=nginx:1.25-alpine --restart=Never >/dev/null 2>&1
kubectl wait pod/verify-ref -n "$NS" --for=condition=Ready --timeout=90s >/dev/null 2>&1
REF=$(kubectl get pod verify-ref -n "$NS" -o jsonpath='{.status.containerStatuses[0].imageID}' 2>/dev/null | grep -Eo 'sha256:[0-9a-f]{64}')
kubectl delete pod verify-ref -n "$NS" --force --grace-period=0 >/dev/null 2>&1
MINE=$(echo "$IMG" | grep -Eo 'sha256:[0-9a-f]{64}')
if [ -n "$REF" ] && [ "$REF" = "$MINE" ]; then ok "digest trùng với nginx:1.25-alpine"; else fail "digest ($MINE) không trùng nginx:1.25-alpine ($REF) — dùng digest từ imageID"; fi

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
