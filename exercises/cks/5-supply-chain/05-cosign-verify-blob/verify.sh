#!/usr/bin/env bash
set -u
NS=cks-505
DIR=/tmp/cks-505
PASS=0; TOTAL=0
ok()   { TOTAL=$((TOTAL+1)); PASS=$((PASS+1)); echo "[PASS] $1"; }
fail() { TOTAL=$((TOTAL+1)); echo "[FAIL] $1"; }

if ! command -v cosign >/dev/null 2>&1; then echo "[SKIP] Không có cosign."; exit 0; fi
if [ ! -f "$DIR/release.yaml" ]; then echo "[SKIP] Chạy setup.sh trước."; exit 0; fi

vb() { cosign verify-blob --key "$DIR/cosign.pub" --signature "$DIR/release.yaml.sig" --insecure-ignore-tlog=true "$1" >/dev/null 2>&1; }

# 1. cặp khoá
if [ -s "$DIR/cosign.key" ] && [ -s "$DIR/cosign.pub" ] && grep -q 'PUBLIC KEY' "$DIR/cosign.pub"; then ok "có cosign.key và cosign.pub trong $DIR"; else fail "thiếu cosign.key/cosign.pub trong $DIR"; fi

# 2. chữ ký hợp lệ cho release.yaml (kiểm tra bằng hành vi)
if [ -s "$DIR/release.yaml.sig" ] && vb "$DIR/release.yaml"; then ok "release.yaml verify-blob thành công"; else fail "release.yaml.sig thiếu hoặc verify release.yaml thất bại"; fi

# 3. mirror phải fail
if [ -s "$DIR/release.yaml.sig" ] && ! vb "$DIR/release-mirror.yaml"; then ok "release-mirror.yaml verify thất bại như mong đợi"; else fail "release-mirror.yaml không được verify-fail (sai chữ ký?)"; fi

# 4. verified.txt
V=$(tr -d '\r' < "$DIR/verified.txt" 2>/dev/null | sed '/^\s*$/d' | sort | tr '\n' ' ')
if [ "$V" = "release.yaml " ]; then ok "verified.txt chỉ chứa release.yaml"; else fail "verified.txt sai (hiện: '$V')"; fi

# 5. deployment đúng bản đã verify
IMG=$(kubectl get deploy release-app -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null)
HN=$(kubectl get deploy release-app -n "$NS" -o jsonpath='{.spec.template.spec.hostNetwork}' 2>/dev/null)
PRIV=$(kubectl get deploy release-app -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].securityContext.privileged}' 2>/dev/null)
if [ "$IMG" = "busybox:1.36" ] && [ "$HN" != "true" ] && [ "$PRIV" != "true" ]; then ok "release-app dùng nội dung release.yaml đã verify"; else fail "release-app sai (image=$IMG hostNetwork=$HN privileged=$PRIV)"; fi

# 6. ready
if kubectl rollout status deploy/release-app -n "$NS" --timeout=90s >/dev/null 2>&1; then ok "release-app Ready"; else fail "release-app chưa Ready"; fi

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
