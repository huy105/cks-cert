#!/usr/bin/env bash
set -u
NS=cks-506
DIR=/tmp/cks-506
SBOM=$DIR/sbom.spdx.json
BAD=3.1.4-r5
PASS=0; TOTAL=0
ok()   { TOTAL=$((TOTAL+1)); PASS=$((PASS+1)); echo "[PASS] $1"; }
fail() { TOTAL=$((TOTAL+1)); echo "[FAIL] $1"; }

# 1. SBOM SPDX JSON
if [ -s "$SBOM" ] && grep -Eq '"spdxVersion"[[:space:]]*:[[:space:]]*"SPDX-' "$SBOM"; then ok "SBOM định dạng SPDX JSON tồn tại"; else fail "$SBOM thiếu hoặc không phải SPDX JSON"; fi

# 2. SBOM đúng image (chứa libcrypto3 đúng version)
if command -v jq >/dev/null 2>&1; then
  if jq -e --arg v "$BAD" 'any(.packages[]?; .name=="libcrypto3" and .versionInfo==$v)' "$SBOM" >/dev/null 2>&1; then ok "SBOM thuộc image chứa libcrypto3 $BAD"; else fail "SBOM không có libcrypto3 $BAD (sai image?)"; fi
else
  if grep -q '"libcrypto3"' "$SBOM" 2>/dev/null && grep -Fq "\"$BAD\"" "$SBOM"; then ok "SBOM thuộc image chứa libcrypto3 $BAD"; else fail "SBOM không có libcrypto3 $BAD (sai image?)"; fi
fi

# 3. deployment
ROLLED=0
kubectl rollout status deploy/data-processor -n "$NS" --timeout=90s >/dev/null 2>&1 && ROLLED=1
LIST=$(kubectl get deploy data-processor -n "$NS" -o jsonpath='{range .spec.template.spec.containers[*]}{.name}={.image}{"\n"}{end}' 2>/dev/null | sort | tr '\n' ' ')
if [ "$LIST" = "collector=alpine:3.20.0 exporter=alpine:3.18.4 " ]; then ok "đã gỡ đúng container, 2 container còn lại giữ nguyên"; else fail "container hiện tại: '${LIST}' (chỉ được gỡ container lỗi)"; fi
if [ "$ROLLED" = 1 ]; then ok "rollout hoàn tất"; else fail "deployment chưa rollout xong"; fi

# 4. kiểm tra thật trong các container đang chạy
POD=$(kubectl get pod -n "$NS" -l app=data-processor -o jsonpath='{range .items[*]}{.metadata.name} {.metadata.deletionTimestamp}{"\n"}{end}' 2>/dev/null | awk 'NF==1{print $1; exit}')
FOUND=0; CHECKED=0
if [ -n "$POD" ]; then
  for c in $(kubectl get pod "$POD" -n "$NS" -o jsonpath='{.spec.containers[*].name}'); do
    OUT=$(kubectl exec -n "$NS" "$POD" -c "$c" -- apk list -I libcrypto3 2>/dev/null) && CHECKED=$((CHECKED+1))
    echo "$OUT" | grep -q "^libcrypto3-$BAD " && FOUND=1
  done
fi
if [ "$CHECKED" -ge 2 ] && [ "$FOUND" = 0 ]; then ok "không còn container nào đang chạy libcrypto3 $BAD"; else fail "vẫn còn (hoặc không kiểm tra được) container chạy libcrypto3 $BAD"; fi

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
