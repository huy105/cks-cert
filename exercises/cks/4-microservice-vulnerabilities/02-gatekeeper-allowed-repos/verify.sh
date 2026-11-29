#!/usr/bin/env bash
set -u
if ! kubectl get crd constrainttemplates.templates.gatekeeper.sh >/dev/null 2>&1; then
  echo "[SKIP] Gatekeeper chưa cài, không chấm được."
  exit 3
fi

pass=0; total=0
check() { local d="$1"; shift; total=$((total+1)); if "$@" >/dev/null 2>&1; then pass=$((pass+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }

# dry-run server một pod; $1=ns $2=image $3=loại (main|init)
try_pod() {
  local ns=$1 img=$2 kind=$3 ov
  if [ "$kind" = init ]; then
    ov="{\"spec\":{\"initContainers\":[{\"name\":\"init\",\"image\":\"$img\",\"command\":[\"true\"]}],\"containers\":[{\"name\":\"verify-pod\",\"image\":\"registry.k8s.io/pause:3.9\"}]}}"
  else
    ov="{\"spec\":{\"containers\":[{\"name\":\"verify-pod\",\"image\":\"$img\"}]}}"
  fi
  kubectl -n "$ns" run verify-pod --image="$img" --restart=Never --dry-run=server --overrides="$ov" 2>&1
}
denied()  { out=$(try_pod "$1" "$2" "$3"); echo "$out" | grep -qi "denied the request\|admission webhook"; }
allowed() { try_pod "$1" "$2" "$3" >/dev/null 2>&1; }

tpl_ok()  { kubectl get constrainttemplate k8sallowedrepos >/dev/null && \
            [ "$(kubectl get constrainttemplate k8sallowedrepos -o jsonpath='{.spec.crd.spec.names.kind}')" = "K8sAllowedRepos" ]; }
con_ok()  { kubectl get k8sallowedrepos cks402-allowed-repos >/dev/null; }
con_deny() { a=$(kubectl get k8sallowedrepos cks402-allowed-repos -o jsonpath='{.spec.enforcementAction}'); [ -z "$a" ] || [ "$a" = deny ]; }
con_params() { p=$(kubectl get k8sallowedrepos cks402-allowed-repos -o jsonpath='{.spec.parameters.repos[*]}'); echo "$p" | grep -q "registry.k8s.io/" && echo "$p" | grep -q "ghcr.io/myorg/"; }
msg_ok() { out=$(try_pod cks-402 busybox:1.36 main); echo "$out" | grep -q "verify-pod" && echo "$out" | grep -q "busybox:1.36"; }

check "ConstraintTemplate k8sallowedrepos sinh kind K8sAllowedRepos" tpl_ok
check "Constraint cks402-allowed-repos tồn tại" con_ok
check "enforcementAction là deny" con_deny
check "Parameter repos chứa 2 prefix yêu cầu" con_params
# CRD/constraint có thể cần vài giây để webhook đồng bộ
sleep 5
check "Image busybox:1.36 bị từ chối trong cks-402" denied cks-402 busybox:1.36 main
check "Message vi phạm nêu tên container và image" msg_ok
check "initContainer image lạ bị từ chối" denied cks-402 docker.io/library/nginx:1.25-alpine init
check "Image registry.k8s.io/pause:3.9 được chấp nhận" allowed cks-402 registry.k8s.io/pause:3.9 main
check "Image ghcr.io/myorg/app:1 được chấp nhận" allowed cks-402 ghcr.io/myorg/app:1 main
check "Namespace cks-402-other không bị ảnh hưởng" allowed cks-402-other busybox:1.36 main

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
