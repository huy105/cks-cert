#!/usr/bin/env bash
# Bài 6-03 cleanup: giải mã lại toàn bộ secret trước khi bỏ encryption để không làm hỏng cluster
set -u
M=/etc/kubernetes/manifests/kube-apiserver.yaml
BK=/root/cks-backup/kube-apiserver.yaml.603

wait_api(){ for i in $(seq 1 60); do kubectl get --raw /readyz --request-timeout=5s >/dev/null 2>&1 && return 0; sleep 5; done; return 1; }
restart_api(){ mv "$M" /root/cks-backup/apiserver-tmp.603.yaml; sleep 25; mv /root/cks-backup/apiserver-tmp.603.yaml "$M"; sleep 10; wait_api; }

if [ -f "$M" ] && grep -q -- '--encryption-provider-config=' "$M"; then
  CFG=$(grep -oE -- '--encryption-provider-config=[^ ]+' "$M" | head -1 | cut -d= -f2-)
  if [ -f "$CFG" ]; then
    KEYNAME=$(grep -m1 -E 'name:' "$CFG" | awk '{print $NF}')
    KEYVAL=$(grep -m1 -E '^[[:space:]]*secret:' "$CFG" | awk '{print $NF}')
    if [ -n "$KEYNAME" ] && [ -n "$KEYVAL" ]; then
      # identity đứng đầu: ghi plaintext, vẫn đọc được dữ liệu đã mã hoá bằng key cũ
      cat > "$CFG" <<EOF
apiVersion: apiserver.config.k8s.io/v1
kind: EncryptionConfiguration
resources:
- resources: ["secrets"]
  providers:
  - identity: {}
  - aescbc:
      keys:
      - name: $KEYNAME
        secret: $KEYVAL
EOF
      if restart_api; then
        kubectl get secrets -A -o json | kubectl replace -f - >/dev/null 2>&1
        echo "[OK] Đã ghi lại toàn bộ secret ở dạng plaintext."
      else
        echo "[WARN] apiserver không lên sau khi đổi sang identity-first, kiểm tra thủ công trước khi restore."
      fi
    else
      echo "[WARN] Không đọc được key từ $CFG, bỏ qua bước giải mã. Có thể secret trong etcd đang ở dạng mã hoá."
    fi
  fi
fi

if [ -f "$BK" ] && [ -f "$M" ] && ! cmp -s "$BK" "$M"; then
  cp "$BK" "$M"
  echo "[..] Đã restore $M, đợi apiserver..."
  sleep 15
  wait_api || echo "[WARN] apiserver chưa Ready sau 5 phút."
fi
rm -f "$BK"

kubectl delete ns cks-603 --ignore-not-found --wait=false >/dev/null 2>&1
rm -rf /etc/kubernetes/enc /root/cks-603
echo "[OK] Đã dọn bài 6-03."
