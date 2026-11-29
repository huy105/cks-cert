#!/usr/bin/env bash
set -u
NS=cks-502
PASS=0; TOTAL=0
ok()   { TOTAL=$((TOTAL+1)); PASS=$((PASS+1)); echo "[PASS] $1"; }
fail() { TOTAL=$((TOTAL+1)); echo "[FAIL] $1"; }

if ! kubectl get k8sallowedrepos ns-allowed-repos >/dev/null 2>&1; then
  fail "chưa có constraint K8sAllowedRepos/ns-allowed-repos"
  echo "SCORE 0/7"; exit 1
fi
ok "constraint ns-allowed-repos tồn tại"

# dry-run server gọi admission webhook của Gatekeeper; retry vì constraint cần thời gian sync
try_pod() { # $1 image  $2 namespace  $3 (init|main)
  local out
  if [ "$3" = "init" ]; then
    out=$(cat <<EOF | kubectl create --dry-run=server -f - 2>&1
apiVersion: v1
kind: Pod
metadata: {name: verify-init, namespace: $2}
spec:
  initContainers:
  - {name: i, image: "$1", command: ["true"]}
  containers:
  - {name: c, image: "registry.k8s.io/pause:3.9"}
EOF
)
  else
    out=$(kubectl run verify-pod -n "$2" --image="$1" --restart=Never --dry-run=server 2>&1)
  fi
  echo "$out"
}
denied() { echo "$1" | grep -qiE 'denied|forbidden|not allowed|repos'; }

# chờ constraint hiệu lực (tối đa ~60s) bằng cách thử image bị cấm
for _ in $(seq 1 15); do
  OUT=$(try_pod busybox:1.36 "$NS" main)
  denied "$OUT" && break
  sleep 4
done

if denied "$OUT"; then ok "image busybox:1.36 bị chặn trong $NS"; else fail "busybox:1.36 vẫn được tạo trong $NS"; fi

OUT=$(try_pod registry.k8s.io/pause:3.9 "$NS" main)
if denied "$OUT"; then fail "registry.k8s.io/pause:3.9 bị chặn nhầm: $(echo "$OUT" | head -1)"; else ok "registry.k8s.io/ và ghcr.io/myorg/ được phép (pause:3.9 pass)"; fi

OUT1=$(try_pod ghcr.io/myorg/app:1 "$NS" main)
OUT2=$(try_pod ghcr.io/other/app:1 "$NS" main)
if ! denied "$OUT1" && denied "$OUT2"; then ok "prefix ghcr.io/myorg/ chính xác (ghcr.io/other bị chặn)"; else fail "sai prefix ghcr.io/myorg/ (myorg phải pass, other phải bị chặn)"; fi

OUT=$(try_pod busybox:1.36 "$NS" init)
if denied "$OUT"; then ok "initContainers cũng bị kiểm tra"; else fail "initContainer image vi phạm vẫn được tạo"; fi

OUT=$(try_pod busybox:1.36 default main)
if denied "$OUT"; then fail "namespace default bị ảnh hưởng (thiếu match.namespaces?)"; else ok "namespace khác không bị ảnh hưởng"; fi

# pod legacy
IMG=$(kubectl get pod legacy -n "$NS" -o jsonpath='{.spec.containers[0].image}' 2>/dev/null)
PH=$(kubectl get pod legacy -n "$NS" -o jsonpath='{.status.phase}' 2>/dev/null)
TOTAL=$((TOTAL+1))
if [[ "$IMG" == registry.k8s.io/* && "$PH" == "Running" ]]; then PASS=$((PASS+1)); echo "[PASS] pod legacy dùng $IMG và Running"; else echo "[FAIL] pod legacy image='$IMG' phase='$PH'"; fi

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
