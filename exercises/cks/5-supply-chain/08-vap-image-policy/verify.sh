#!/usr/bin/env bash
set -u
NS=cks-508
P=cks-508-image-policy
PASS=0; TOTAL=0
ok()   { TOTAL=$((TOTAL+1)); PASS=$((PASS+1)); echo "[PASS] $1"; }
fail() { TOTAL=$((TOTAL+1)); echo "[FAIL] $1"; }

kubectl get ns "$NS" >/dev/null 2>&1 || { echo "[SKIP] chưa có namespace $NS (chạy setup.sh trước)"; exit 0; }

DIGEST=sha256:$(printf 'a%.0s' $(seq 1 64))

# pod <namespace> <image> [initImage] -> thử tạo bằng server dry-run
pod() {
  local init=""
  [ -n "${3:-}" ] && init="
  initContainers:
  - {name: i, image: \"$3\"}"
  kubectl create --dry-run=server -f - 2>&1 <<YAML
apiVersion: v1
kind: Pod
metadata: {name: verify-pod, namespace: $1}
spec:$init
  containers:
  - {name: c, image: "$2"}
YAML
}
denied_by_policy() { echo "$1" | grep -q "ValidatingAdmissionPolicy '$P'"; }
deny()  { local out; out=$(pod "$NS" "$2" "${3:-}"); if denied_by_policy "$out"; then ok "bị chặn: $1"; else fail "phải bị chặn bởi $P: $1"; fi; }
allow() { local out; if out=$(pod "$NS" "$2" "${3:-}"); then ok "được phép: $1"; else fail "phải được phép: $1 -> $out"; fi; }

# chờ policy có hiệu lực
if kubectl get validatingadmissionpolicy "$P" >/dev/null 2>&1; then
  for _ in $(seq 1 15); do denied_by_policy "$(pod "$NS" nginx:latest)" && break; sleep 2; done
fi

deny "tên ngắn nginx:1.25-alpine"          nginx:1.25-alpine
deny "registry lạ ghcr.io"                 ghcr.io/example/app:1.0
deny "registry giả mạo tiền tố"            registry.k8s.io.evil.com/pause:3.10
deny "tag latest"                          docker.io/library/nginx:latest
deny "không có tag"                        docker.io/library/nginx
deny "initContainer vi phạm"               registry.k8s.io/pause:3.10 docker.io/library/busybox:latest

allow "registry.k8s.io có tag"             registry.k8s.io/pause:3.10
allow "docker.io/library pin digest"       "docker.io/library/nginx@$DIGEST"
allow "initContainer hợp lệ"               docker.io/library/nginx:1.25-alpine docker.io/library/busybox:1.36

OUT=$(kubectl set image pod/existing -n "$NS" 'existing=docker.io/library/nginx:latest' --dry-run=server 2>&1)
if denied_by_policy "$OUT"; then ok "UPDATE pod sang image vi phạm bị chặn"; else fail "UPDATE pod chưa bị chặn"; fi

if kubectl get validatingadmissionpolicy "$P" >/dev/null 2>&1 && OUT=$(pod default nginx:latest); then ok "namespace khác không bị ảnh hưởng"; else fail "policy chưa tồn tại hoặc đang chặn cả namespace khác"; fi

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
