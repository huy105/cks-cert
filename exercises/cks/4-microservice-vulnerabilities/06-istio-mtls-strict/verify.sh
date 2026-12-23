#!/usr/bin/env bash
set -u
NS=cks-406
OUT=cks-406-out

if ! kubectl get crd peerauthentications.security.istio.io >/dev/null 2>&1; then
  echo "[SKIP] Istio chưa cài, không chấm được."
  exit 3
fi

pass=0; total=0
check() { local d="$1"; shift; total=$((total+1)); if "$@" >/dev/null 2>&1; then pass=$((pass+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }

inject_label() {
  [ "$(kubectl get ns "$NS" -o jsonpath='{.metadata.labels.istio-injection}')" = "enabled" ] || \
  [ -n "$(kubectl get ns "$NS" -o jsonpath="{.metadata.labels['istio\.io/rev']}")" ]
}
# sidecar có thể nằm ở containers hoặc initContainers (native sidecar); bỏ qua pod đang xoá
has_sidecar() {
  local rows
  rows=$(kubectl -n "$NS" get pod -l app="$1" -o jsonpath='{range .items[*]}{.metadata.deletionTimestamp}{"|"}{.spec.containers[*].name}{" "}{.spec.initContainers[*].name}{"\n"}{end}' | grep '^|')
  [ -n "$rows" ] && ! echo "$rows" | grep -qv "istio-proxy"
}
ready() { kubectl -n "$NS" rollout status deploy/"$1" --timeout=90s; }
pa_strict() { [ "$(kubectl -n "$NS" get peerauthentication default -o jsonpath='{.spec.mtls.mode}')" = "STRICT" ]; }
pa_no_exception() {
  local rows
  pa_strict || return 1
  [ -z "$(kubectl -n "$NS" get peerauthentication default -o jsonpath='{.spec.selector}{.spec.portLevelMtls}')" ] || return 1
  rows=$(kubectl -n "$NS" get peerauthentication -o jsonpath='{range .items[*]}{.spec.mtls.mode}{" "}{.spec.portLevelMtls}{"\n"}{end}')
  ! echo "$rows" | grep -q "PERMISSIVE\|DISABLE"
}
mesh_wide_untouched() {
  [ "$(kubectl -n istio-system get peerauthentication default -o jsonpath='{.spec.mtls.mode}' 2>/dev/null)" != "STRICT" ]
}
curl_from() { kubectl -n "$1" exec deploy/client -c client -- curl -sf -m 5 -o /dev/null "http://web.$NS"; }
in_mesh_ok() { has_sidecar client && curl_from "$NS"; }
# client ngoài mesh phải chạy được exec thì kết quả curl lỗi mới có ý nghĩa
out_blocked() { kubectl -n "$OUT" exec deploy/client -c client -- true && ! curl_from "$OUT"; }

check "Namespace $NS bật sidecar injection" inject_label
check "Deployment web sẵn sàng" ready web
check "Deployment client sẵn sàng" ready client
check "Pod web có istio-proxy" has_sidecar web
check "Pod client có istio-proxy" has_sidecar client
check "PeerAuthentication default trong $NS là STRICT" pa_strict
check "Không có ngoại lệ (selector/port/PERMISSIVE/DISABLE)" pa_no_exception
check "Không bật STRICT toàn mesh (istio-system)" mesh_wide_untouched
check "Client trong mesh gọi được web" in_mesh_ok
check "Client ngoài mesh bị từ chối" out_blocked

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
