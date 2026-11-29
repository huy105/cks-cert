#!/usr/bin/env bash
set -u
NS=cks-404
SA="system:serviceaccount:$NS:reader"
pass=0; total=0
check() { local d="$1"; shift; total=$((total+1)); if "$@" >/dev/null 2>&1; then pass=$((pass+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }

no_env_secret() {
  ! kubectl -n "$NS" get deploy app -o yaml | grep -q "secretKeyRef\|secretRef"
}
volume_ok() {
  [ "$(kubectl -n "$NS" get deploy app -o jsonpath='{.spec.template.spec.volumes[?(@.secret.secretName=="db-cred")].secret.defaultMode}')" = "256" ] && \
  [ "$(kubectl -n "$NS" get deploy app -o jsonpath='{.spec.template.spec.containers[0].volumeMounts[?(@.mountPath=="/etc/db")].readOnly}')" = "true" ]
}
pod_ready() {
  kubectl -n "$NS" rollout status deploy/app --timeout=60s && \
  [ "$(kubectl -n "$NS" get deploy app -o jsonpath='{.status.availableReplicas}')" = "1" ] && \
  [ "$(kubectl -n "$NS" get deploy app -o jsonpath='{.status.replicas}')" = "1" ]
}
pod_reads_secret() {
  [ "$(kubectl -n "$NS" exec deploy/app -- cat /etc/db/pass 2>/dev/null)" = "S3cr3t-P@ss" ] && \
  [ "$(kubectl -n "$NS" exec deploy/app -- stat -Lc %a /etc/db/pass 2>/dev/null)" = "400" ]
}
token_ok() {
  expected=$(kubectl -n "$NS" get secret legacy-token -o jsonpath='{.data.token}' | base64 -d)
  [ -f /tmp/cks-404/token.txt ] && [ "$(tr -d '\r\n' < /tmp/cks-404/token.txt)" = "$expected" ] && [ -n "$expected" ]
}
can()  { [ "$(kubectl auth can-i "$@" --as="$SA" -n "$NS" 2>/dev/null)" = "yes" ]; }
cant() { [ "$(kubectl auth can-i "$@" --as="$SA" -n "$NS" 2>/dev/null)" = "no" ]; }

check "Deployment app không còn env từ secret" no_env_secret
check "Volume db-cred defaultMode 0400 và mount /etc/db readOnly" volume_ok
check "Deployment app rollout xong (1/1)" pod_ready
check "Trong pod: /etc/db/pass đúng giá trị, quyền 400" pod_reads_secret
check "File /tmp/cks-404/token.txt chứa token đã giải mã" token_ok
check "reader get được secret/db-cred" can get secret/db-cred
check "reader KHÔNG get được secret/legacy-token" cant get secret/legacy-token
check "reader KHÔNG list được secrets" cant list secrets
check "reader KHÔNG watch được secrets" cant watch secrets

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
