#!/usr/bin/env bash
set -u
NS=cks-401
pass=0; total=0
check() { local d="$1"; shift; total=$((total+1)); if "$@" >/dev/null 2>&1; then pass=$((pass+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }

lbl() { kubectl get ns "$NS" -o jsonpath="{.metadata.labels['pod-security\.kubernetes\.io/$1']}" 2>/dev/null; }

l_enforce() { [ "$(lbl enforce)" = "restricted" ]; }
l_version() { v=$(lbl enforce-version); [ -z "$v" ] || [ "$v" = "latest" ]; }
l_warn_audit() { [ "$(lbl warn)" = "restricted" ] && [ "$(lbl audit)" = "restricted" ]; }

bad_rejected() {
  out=$(kubectl -n "$NS" run verify-bad --image=busybox:1.36 --dry-run=server \
    --overrides='{"spec":{"containers":[{"name":"verify-bad","image":"busybox:1.36","securityContext":{"privileged":true}}]}}' 2>&1)
  echo "$out" | grep -q "PodSecurity"
}

good_admitted() {
  kubectl -n "$NS" run verify-good --image=busybox:1.36 --dry-run=server \
    --overrides='{"spec":{"securityContext":{"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}},"containers":[{"name":"verify-good","image":"busybox:1.36","securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]}}}]}}'
}

dep_ok() {
  n=$1
  g=$(kubectl -n "$NS" get deploy "$n" -o jsonpath='{.metadata.generation}') || return 1
  o=$(kubectl -n "$NS" get deploy "$n" -o jsonpath='{.status.observedGeneration}')
  r=$(kubectl -n "$NS" get deploy "$n" -o jsonpath='{.spec.replicas}')
  s=$(kubectl -n "$NS" get deploy "$n" -o jsonpath='{.status.replicas}')
  u=$(kubectl -n "$NS" get deploy "$n" -o jsonpath='{.status.updatedReplicas}')
  a=$(kubectl -n "$NS" get deploy "$n" -o jsonpath='{.status.availableReplicas}')
  i=$(kubectl -n "$NS" get deploy "$n" -o jsonpath='{.spec.template.spec.containers[0].image}')
  [ "$g" = "$o" ] && [ "$r" = 2 ] && [ "${s:-0}" = 2 ] && [ "${u:-0}" = 2 ] && [ "${a:-0}" = 2 ] && [ "$i" = "busybox:1.36" ]
}

check "Label enforce=restricted trên ns $NS" l_enforce
check "enforce-version là latest (hoặc không đặt)" l_version
check "Label warn và audit = restricted" l_warn_audit
check "Pod privileged bị PSA từ chối trong $NS" bad_rejected
check "Pod tuân thủ restricted vẫn được chấp nhận" good_admitted
check "Deployment web rollout xong (2/2, image giữ nguyên)" dep_ok web
check "Deployment worker rollout xong (2/2, image giữ nguyên)" dep_ok worker
check "Deployment cache rollout xong (2/2, image giữ nguyên)" dep_ok cache

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
