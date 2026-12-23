#!/usr/bin/env bash
set -u
NS=cks-407
if ! kubectl get crd constrainttemplates.templates.gatekeeper.sh >/dev/null 2>&1; then
  echo "[SKIP] Gatekeeper chưa cài, không chấm được."
  exit 3
fi

pass=0; total=0
check() { local d="$1"; shift; total=$((total+1)); if "$@" >/dev/null 2>&1; then pass=$((pass+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }

# dry-run server một pod
# $1=ns $2=label team (none|empty|ok) $3=privileged (no|main|init|false)
try_pod() {
  local ns=$1 labels="" main_sc="" init=""
  case "$2" in
    ok)    labels='labels: {team: blue}' ;;
    empty) labels='labels: {team: ""}' ;;
  esac
  case "$3" in
    main)  main_sc='securityContext: {privileged: true}' ;;
    false) main_sc='securityContext: {privileged: false}' ;;
    init)  init='initContainers: [{name: init, image: "busybox:1.36", command: ["true"], securityContext: {privileged: true}}]' ;;
  esac
  kubectl -n "$ns" create --dry-run=server -f - 2>&1 <<YAML
apiVersion: v1
kind: Pod
metadata:
  name: verify-pod
  $labels
spec:
  $init
  containers:
  - name: app
    image: busybox:1.36
    $main_sc
YAML
}
# bị từ chối bởi đúng constraint $1
denied_by() { local c=$1; shift; out=$(try_pod "$@"); echo "$out" | grep -q "denied the request" && echo "$out" | grep -q "\[$c\]"; }
accepted()  { try_pod "$@" >/dev/null; }

kind_of() { kubectl get constrainttemplate "$1" -o jsonpath='{.spec.crd.spec.names.kind}'; }
tpl_priv()   { [ "$(kind_of k8sblockprivileged)" = "K8sBlockPrivileged" ]; }
tpl_labels() { [ "$(kind_of k8srequiredlabels)" = "K8sRequiredLabels" ]; }
con_deny() { kubectl get "$1" "$2" >/dev/null || return 1; a=$(kubectl get "$1" "$2" -o jsonpath='{.spec.enforcementAction}'); [ -z "$a" ] || [ "$a" = deny ]; }
params_ok() { kubectl get k8srequiredlabels cks407-require-team -o jsonpath='{.spec.parameters.labels[*]}' | grep -qw team; }

check "ConstraintTemplate k8sblockprivileged sinh kind K8sBlockPrivileged" tpl_priv
check "ConstraintTemplate k8srequiredlabels sinh kind K8sRequiredLabels" tpl_labels
check "Constraint cks407-block-privileged (deny)" con_deny k8sblockprivileged cks407-block-privileged
check "Constraint cks407-require-team (deny)" con_deny k8srequiredlabels cks407-require-team
check "Parameter labels chứa team" params_ok

# đợi webhook đồng bộ (tối đa ~30s), chỉ khi constraint đã tồn tại
if kubectl get k8sblockprivileged cks407-block-privileged >/dev/null 2>&1; then
  for _ in $(seq 1 15); do denied_by cks407-block-privileged "$NS" ok main && break; sleep 2; done
fi

check "Container privileged bị từ chối" denied_by cks407-block-privileged "$NS" ok main
check "initContainer privileged bị từ chối" denied_by cks407-block-privileged "$NS" ok init
check "Pod thiếu label team bị từ chối" denied_by cks407-require-team "$NS" none no
check "Label team rỗng bị từ chối" denied_by cks407-require-team "$NS" empty no
check "Pod hợp lệ (có team, không privileged) được chấp nhận" accepted "$NS" ok no
check "Pod hợp lệ với privileged: false được chấp nhận" accepted "$NS" ok false
check "Namespace cks-407-other không bị ảnh hưởng" accepted cks-407-other none main

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
