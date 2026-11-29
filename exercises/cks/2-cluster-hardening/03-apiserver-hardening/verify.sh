#!/usr/bin/env bash
# Verify bài 2-03
set -u
MANIFEST=/etc/kubernetes/manifests/kube-apiserver.yaml
BACKUP=/root/cks-backup/kube-apiserver.yaml.cks-203
NS=cks-203
pass=0; total=0

ok()  { total=$((total+1)); pass=$((pass+1)); echo "[PASS] $1"; }
bad() { total=$((total+1)); echo "[FAIL] $1"; }

if [ ! -r "$MANIFEST" ]; then
  echo "[SKIP] Không đọc được $MANIFEST - chạy verify trên control-plane bằng root."
  echo "SCORE 0/0"
  exit 1
fi

[ -f "$BACKUP" ] && ok "Có backup $BACKUP" || bad "Thiếu backup $BACKUP (chưa chạy setup?)"

grep -Eq -- '^\s*-\s+--profiling=false\s*$' "$MANIFEST" && ok "--profiling=false" || bad "Thiếu --profiling=false"
grep -Eq -- '^\s*-\s+--tls-min-version=VersionTLS1[23]\s*$' "$MANIFEST" && ok "--tls-min-version=VersionTLS12 (hoặc 13)" || bad "Thiếu --tls-min-version=VersionTLS12"

cnt="$(grep -Ec -- '--enable-admission-plugins=' "$MANIFEST")"
line="$(grep -E -- '--enable-admission-plugins=' "$MANIFEST" | head -1)"
if [ "$cnt" = "1" ] && echo "$line" | grep -q NodeRestriction && echo "$line" | grep -q AlwaysPullImages; then
  ok "Một flag --enable-admission-plugins có NodeRestriction + AlwaysPullImages"
else
  bad "--enable-admission-plugins sai (số dòng=$cnt): $line"
fi

ls /etc/kubernetes/manifests/ | grep -vE '^(etcd|kube-apiserver|kube-controller-manager|kube-scheduler)\.yaml$' | grep -q . \
  && bad "Có file lạ trong /etc/kubernetes/manifests (backup để nhầm chỗ?)" || ok "Thư mục manifests sạch (không file lạ)"

# apiserver sống lại
up=1
for i in $(seq 1 30); do
  if kubectl get --raw /readyz >/dev/null 2>&1; then up=0; break; fi
  sleep 5
done
[ "$up" = 0 ] && ok "kube-apiserver trả lời /readyz" || bad "kube-apiserver không lên (kiểm tra crictl logs)"

if [ "$up" = 0 ]; then
  # profiling thật sự tắt: /debug/pprof không tồn tại
  if kubectl get --raw /debug/pprof/ >/dev/null 2>&1; then bad "/debug/pprof vẫn truy cập được (profiling còn bật)"; else ok "/debug/pprof không truy cập được"; fi

  # AlwaysPullImages có hiệu lực: pod tạo ra bị ép imagePullPolicy=Always
  kubectl create namespace "$NS" >/dev/null 2>&1
  kubectl delete pod verify-pull -n "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
  kubectl run verify-pull -n "$NS" --image=nginx:1.25-alpine --image-pull-policy=IfNotPresent >/dev/null 2>&1
  pol="$(kubectl get pod verify-pull -n "$NS" -o jsonpath='{.spec.containers[0].imagePullPolicy}' 2>/dev/null)"
  kubectl delete pod verify-pull -n "$NS" --ignore-not-found --wait=false >/dev/null 2>&1
  if [ "$pol" = "Always" ]; then ok "AlwaysPullImages hoạt động (imagePullPolicy ép thành Always)"; else bad "imagePullPolicy='$pol' (admission AlwaysPullImages chưa có hiệu lực)"; fi
else
  bad "Bỏ qua kiểm tra pprof (apiserver down)"
  bad "Bỏ qua kiểm tra AlwaysPullImages (apiserver down)"
fi

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
