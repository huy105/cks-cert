#!/usr/bin/env bash
set -u
NS=cks-507
DIR=/tmp/cks-507
M=$DIR/manifests
F=$DIR/vulnerable-images.txt
PASS=0; TOTAL=0
ok()   { TOTAL=$((TOTAL+1)); PASS=$((PASS+1)); echo "[PASS] $1"; }
fail() { TOTAL=$((TOTAL+1)); echo "[FAIL] $1"; }

command -v trivy >/dev/null 2>&1 || { echo "[SKIP] không có trivy"; exit 0; }
[ -d "$M" ] || { echo "[SKIP] thiếu $M (chạy setup.sh trước)"; exit 0; }

# A. manifest
if trivy config -q --severity HIGH,CRITICAL --ignorefile /dev/null --exit-code 1 "$M" >/dev/null 2>&1; then ok "trivy config: không còn HIGH/CRITICAL"; else fail "trivy config còn HIGH/CRITICAL (hoặc quét lỗi)"; fi
if grep -rq 'trivy:ignore' "$M" || [ -e "$M/.trivyignore" ]; then fail "không được dùng trivy:ignore/.trivyignore"; else ok "không dùng ignore để né lỗi"; fi

for d in report agent; do
  J() { kubectl get deploy "$d" -n "$NS" -o jsonpath="$1" 2>/dev/null; }
  BADLIVE="$(J '{.spec.template.spec.hostNetwork}{.spec.template.spec.hostPID}{.spec.template.spec.containers[*].securityContext.privileged}' | sed 's/false//g')$(J '{.spec.template.spec.volumes[*].hostPath.path}')$(J '{.spec.template.spec.containers[*].securityContext.capabilities.add}')"
  RO=$(J '{.spec.template.spec.containers[0].securityContext.readOnlyRootFilesystem}')
  IMG=$(J '{.spec.template.spec.containers[0].image}')
  if [ -z "$BADLIVE" ] && [ "$RO" = "true" ] && [ "$IMG" = "busybox:1.36" ] && kubectl rollout status "deploy/$d" -n "$NS" --timeout=60s >/dev/null 2>&1; then
    ok "deployment $d trong cluster đã là bản an toàn và Ready"
  else
    fail "deployment $d chưa apply bản sửa / chưa Ready / đổi image"
  fi
done

# B. CVE
norm() { sed -e 's/\r//g' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e 's#^docker\.io/##' -e 's#^library/##' | grep -v '^$' | sort -u; }
EXPECTED=$(printf '%s\n' alpine:3.18.4 nginx:1.25.2-alpine redis:7.2.1-alpine | sort)
if [ -f "$F" ]; then GOT=$(norm < "$F"); else GOT=""; fi
MISS=$(comm -23 <(echo "$EXPECTED") <(echo "$GOT") | grep -c .)
EXTRA=$(comm -13 <(echo "$EXPECTED") <(echo "$GOT") | grep -c .)
if [ -n "$GOT" ] && [ "$MISS" -eq 0 ]; then ok "tìm đủ image dính CVE-2023-5363"; else fail "$F còn thiếu $MISS image"; fi
if [ -n "$GOT" ] && [ "$EXTRA" -eq 0 ]; then ok "không liệt kê thừa image"; else fail "$F thiếu file hoặc thừa $EXTRA dòng"; fi

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
