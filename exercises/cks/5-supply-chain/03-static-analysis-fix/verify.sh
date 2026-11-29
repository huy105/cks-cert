#!/usr/bin/env bash
set -u
NS=cks-503
DIR=/tmp/cks-503
PASS=0; TOTAL=0
ok()   { TOTAL=$((TOTAL+1)); PASS=$((PASS+1)); echo "[PASS] $1"; }
fail() { TOTAL=$((TOTAL+1)); echo "[FAIL] $1"; }

if [ ! -f "$DIR/pod.yaml" ] || [ ! -f "$DIR/Dockerfile" ]; then
  echo "[SKIP] Thiếu file trong $DIR (chạy setup.sh trước)."; exit 0
fi

f() { kubectl create --dry-run=client -f "$DIR/pod.yaml" -o jsonpath="$1" 2>/dev/null; }
C='{.spec.containers[0].securityContext'

# --- pod.yaml ---
[ -z "$(f '{.spec.hostNetwork}{.spec.hostPID}' | tr -d 'false')" ] && ok "pod.yaml: không hostNetwork/hostPID" || fail "pod.yaml: còn hostNetwork/hostPID"
[ "$(f "${C}.privileged}")" != "true" ] && ok "pod.yaml: không privileged" || fail "pod.yaml: vẫn privileged"
IMG=$(f '{.spec.containers[0].image}')
if [[ "$IMG" == *:* && "$IMG" != *:latest && "$IMG" != "" ]]; then ok "pod.yaml: image pin tag ($IMG)"; else fail "pod.yaml: image '$IMG' chưa pin tag"; fi
[ "$(f "${C}.allowPrivilegeEscalation}")" = "false" ] && ok "pod.yaml: allowPrivilegeEscalation=false" || fail "pod.yaml: allowPrivilegeEscalation chưa false"
[ "$(f "${C}.readOnlyRootFilesystem}")" = "true" ] && ok "pod.yaml: readOnlyRootFilesystem=true" || fail "pod.yaml: readOnlyRootFilesystem chưa true"
UID_=$(f "${C}.runAsUser}"); RNR=$(f "${C}.runAsNonRoot}")
if [ "$RNR" = "true" ] && [ -n "$UID_" ] && [ "$UID_" != "0" ]; then ok "pod.yaml: non-root (uid $UID_)"; else fail "pod.yaml: cần runAsNonRoot=true và runAsUser != 0"; fi
[ "$(f "${C}.capabilities.drop}" | tr -d '[]"' )" = "ALL" ] && ok "pod.yaml: drop ALL capabilities" || fail "pod.yaml: chưa drop ALL"
[ "$(f "${C}.seccompProfile.type}")" = "RuntimeDefault" ] || [ "$(f '{.spec.securityContext.seccompProfile.type}')" = "RuntimeDefault" ] && ok "pod.yaml: seccomp RuntimeDefault" || fail "pod.yaml: thiếu seccompProfile RuntimeDefault"
if [ -n "$(f '{.spec.containers[0].resources.limits.cpu}')" ] && [ -n "$(f '{.spec.containers[0].resources.limits.memory}')" ]; then ok "pod.yaml: có limits cpu+memory"; else fail "pod.yaml: thiếu limits cpu/memory"; fi

# kubesec
KS=$(kubesec scan "$DIR/pod.yaml" 2>/dev/null)
if command -v jq >/dev/null 2>&1; then
  if echo "$KS" | jq -e '.[0].scoring.critical // [] | length == 0' >/dev/null 2>&1; then ok "kubesec: không có critical"; else fail "kubesec: còn critical"; fi
else
  echo "$KS" | grep -q '"critical"' && fail "kubesec: còn critical" || ok "kubesec: không có critical"
fi

# live pod
L_PRIV=$(kubectl get pod app -n "$NS" -o jsonpath='{.spec.containers[0].securityContext.privileged}' 2>/dev/null)
L_RO=$(kubectl get pod app -n "$NS" -o jsonpath='{.spec.containers[0].securityContext.readOnlyRootFilesystem}' 2>/dev/null)
L_PH=$(kubectl get pod app -n "$NS" -o jsonpath='{.status.phase}' 2>/dev/null)
if [ "$L_PH" = "Running" ] && [ "$L_PRIV" != "true" ] && [ "$L_RO" = "true" ]; then ok "pod app trong cluster đã dùng bản sửa và Running"; else fail "pod app trong cluster chưa phải bản đã sửa (phase=$L_PH)"; fi

# --- Dockerfile ---
D="$DIR/Dockerfile"
NFROM=$(grep -Eic '^\s*FROM\s' "$D")
BAD_FROM=$(grep -Ei '^\s*FROM\s' "$D" | grep -Ev '^\s*FROM\s+\S+:[^ ]+' | grep -Eiv 'FROM\s+scratch' | wc -l)
LATEST=$(grep -Ei '^\s*FROM\s' "$D" | grep -ci ':latest')
if [ "$NFROM" -ge 2 ] && [ "$BAD_FROM" -eq 0 ] && [ "$LATEST" -eq 0 ]; then ok "Dockerfile: multi-stage ($NFROM stage), base image có tag cố định"; else fail "Dockerfile: cần >=2 stage và mọi FROM pin tag (không latest)"; fi
LASTUSER=$(grep -Ei '^\s*USER\s' "$D" | tail -1 | awk '{print $2}')
LASTFROM_LINE=$(grep -nEi '^\s*FROM\s' "$D" | tail -1 | cut -d: -f1)
USER_LINE=$(grep -nEi '^\s*USER\s' "$D" | tail -1 | cut -d: -f1)
if [ -n "$LASTUSER" ] && [ "${LASTUSER%%:*}" != "root" ] && [ "${LASTUSER%%:*}" != "0" ] && [ "${USER_LINE:-0}" -gt "$LASTFROM_LINE" ]; then ok "Dockerfile: stage cuối USER $LASTUSER"; else fail "Dockerfile: stage cuối chưa có USER non-root"; fi
if grep -Eiq '^\s*(ENV|ARG)\s+\S*(PASSWORD|SECRET|TOKEN|KEY)' "$D"; then fail "Dockerfile: còn secret trong ENV/ARG"; else ok "Dockerfile: không còn secret trong ENV/ARG"; fi
if grep -Eiq '^\s*ADD\s+https?://' "$D"; then fail "Dockerfile: còn ADD URL"; else ok "Dockerfile: không ADD URL"; fi
if hadolint --failure-threshold warning "$D" >/dev/null 2>&1; then ok "hadolint: sạch (>= warning)"; else fail "hadolint còn cảnh báo (chạy: hadolint $D)"; fi

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
