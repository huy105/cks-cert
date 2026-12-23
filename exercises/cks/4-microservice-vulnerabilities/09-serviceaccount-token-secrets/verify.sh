#!/usr/bin/env bash
set -u
NS=cks-409
TOKEN_FILE=/var/run/secrets/tokens/api-token
pass=0; total=0
check() { local d="$1"; shift; total=$((total+1)); if "$@" >/dev/null 2>&1; then pass=$((pass+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }

# pod đang chạy (bỏ qua pod đang xoá)
POD=$(kubectl -n "$NS" get pod -l app=api -o jsonpath='{range .items[*]}{.metadata.deletionTimestamp}{"|"}{.metadata.name}{"\n"}{end}' 2>/dev/null | grep '^|' | head -1 | cut -d'|' -f2)
inpod() { [ -n "$POD" ] && kubectl -n "$NS" exec "$POD" -- "$@"; }

sa_off() { [ "$(kubectl -n "$NS" get sa api-sa -o jsonpath='{.automountServiceAccountToken}')" = "false" ]; }
deploy_ok() {
  kubectl -n "$NS" rollout status deploy/api --timeout=60s && \
  [ "$(kubectl -n "$NS" get deploy api -o jsonpath='{.status.availableReplicas},{.status.replicas},{.spec.template.spec.serviceAccountName},{.spec.template.spec.containers[0].image}')" = "1,1,api-sa,busybox:1.36" ]
}
no_default_token() { inpod true && ! inpod test -e /var/run/secrets/kubernetes.io/serviceaccount/token; }

token() { inpod cat "$TOKEN_FILE" 2>/dev/null; }
claims() {
  local p
  p=$(token | cut -d. -f2 | tr '_-' '/+')
  [ -n "$p" ] || return 1
  while [ $(( ${#p} % 4 )) -ne 0 ]; do p="$p="; done
  echo "$p" | base64 -d
}
num() { claims | grep -o "\"$1\":[0-9]*" | head -1 | cut -d: -f2; }
ttl_ok() { e=$(num exp); i=$(num iat); [ -n "$e" ] && [ -n "$i" ] && [ $((e - i)) -eq 600 ]; }
# TokenReview: apiserver xác nhận token hợp lệ cho audience $1
review() {
  local t; t=$(token); [ -n "$t" ] || return 1
  kubectl create -o jsonpath='{.status.authenticated},{.status.user.username}' -f - <<YAML
apiVersion: authentication.k8s.io/v1
kind: TokenReview
spec:
  token: "$t"
  $1
YAML
}
aud_vault() { [ "$(review 'audiences: ["vault"]')" = "true,system:serviceaccount:$NS:api-sa" ]; }
aud_not_apiserver() { local r; r=$(review '') || return 1; case "$r" in true*) return 1 ;; *) return 0 ;; esac; }
token_ro() { inpod test -s "$TOKEN_FILE" && ! inpod touch /var/run/secrets/tokens/x; }

tls_type() { [ "$(kubectl -n "$NS" get secret api-tls -o jsonpath='{.type}')" = "kubernetes.io/tls" ]; }
tls_content() {
  local f want got
  for f in tls.crt tls.key; do
    want=$(kubectl -n "$NS" get secret api-tls -o jsonpath="{.data['tls\.${f#tls.}']}" | base64 -d)
    got=$(inpod cat /etc/tls/$f) || return 1
    [ -n "$want" ] && [ "$want" = "$got" ] || return 1
  done
}
tls_mode() { [ "$(inpod stat -Lc %a /etc/tls/tls.key)" = "400" ] && [ "$(inpod stat -Lc %a /etc/tls/tls.crt)" = "400" ]; }
tls_ro() {
  inpod test -s /etc/tls/tls.crt && \
  [ "$(kubectl -n "$NS" get deploy api -o jsonpath='{.spec.template.spec.containers[0].volumeMounts[?(@.mountPath=="/etc/tls")].readOnly}')" = "true" ]
}

check "ServiceAccount api-sa tắt automountServiceAccountToken" sa_off
check "Deployment api 1/1, dùng api-sa, image giữ nguyên" deploy_ok
check "Pod không còn token mặc định" no_default_token
check "Token $TOKEN_FILE hợp lệ cho audience vault (user api-sa)" aud_vault
check "Token KHÔNG dùng được với kube-apiserver" aud_not_apiserver
check "Token có thời hạn 600s" ttl_ok
check "Thư mục token mount read-only" token_ro
check "Secret api-tls kiểu kubernetes.io/tls" tls_type
check "/etc/tls/tls.crt, tls.key đúng nội dung secret" tls_content
check "File TLS trong pod quyền 400" tls_mode
check "/etc/tls mount readOnly: true" tls_ro

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
