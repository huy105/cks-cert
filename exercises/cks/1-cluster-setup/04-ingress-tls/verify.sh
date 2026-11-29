#!/usr/bin/env bash
# Verify bài 1-04
set -u
NS=cks-104
DIR=/tmp/cks-104
PASS=0; TOTAL=0

chk() {
  local desc="$1"; shift
  TOTAL=$((TOTAL+1))
  if "$@" >/dev/null 2>&1; then echo "[PASS] $desc"; PASS=$((PASS+1)); else echo "[FAIL] $desc"; fi
}
jp() { kubectl -n "$NS" get "$1" "$2" -o jsonpath="$3"; }
b64() { base64 < "$1" | tr -d '\n'; }

chk "Secret web-tls có type kubernetes.io/tls" test "$(jp secret web-tls '{.type}')" = "kubernetes.io/tls"
chk "tls.crt trong Secret khớp /tmp/cks-104/tls.crt" test "$(jp secret web-tls '{.data.tls\.crt}')" = "$(b64 $DIR/tls.crt)"
chk "tls.key trong Secret khớp /tmp/cks-104/tls.key" test "$(jp secret web-tls '{.data.tls\.key}')" = "$(b64 $DIR/tls.key)"
chk "Ingress web tồn tại, ingressClassName=nginx" test "$(jp ingress web '{.spec.ingressClassName}')" = "nginx"
chk "Rule host shop.cks.local -> service web:80" test "$(jp ingress web '{.spec.rules[0].host}/{.spec.rules[0].http.paths[0].backend.service.name}:{.spec.rules[0].http.paths[0].backend.service.port.number}')" = "shop.cks.local/web:80"
chk "spec.tls: hosts shop.cks.local + secretName web-tls" test "$(jp ingress web '{.spec.tls[0].hosts[0]}/{.spec.tls[0].secretName}')" = "shop.cks.local/web-tls"
chk "Service web vẫn là ClusterIP" test "$(jp svc web '{.spec.type}')" = "ClusterIP"

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
