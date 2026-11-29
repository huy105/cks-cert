#!/usr/bin/env bash
# Setup bài 5-01: ImagePolicyWebhook. Chạy trên control-plane (root).
set -u
NS=cks-501
MANIFEST=/etc/kubernetes/manifests/kube-apiserver.yaml
ADM=/etc/kubernetes/admission
BK=/root/cks-backup

if [ ! -f "$MANIFEST" ]; then
  echo "[SKIP] Không thấy $MANIFEST: hãy chạy setup trên control-plane node (root)."
  exit 0
fi
if [ "$(id -u)" -ne 0 ]; then
  echo "[SKIP] Cần chạy bằng root (sudo bash setup.sh)."
  exit 0
fi

kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f - >/dev/null

mkdir -p "$BK" "$ADM"
# Backup manifest gốc (chỉ khi chưa có backup, và manifest chưa bị sửa)
if [ ! -f "$BK/kube-apiserver.yaml.5-01" ] && ! grep -q ImagePolicyWebhook "$MANIFEST"; then
  cp -a "$MANIFEST" "$BK/kube-apiserver.yaml.5-01"
  echo "[INFO] Đã backup apiserver manifest -> $BK/kube-apiserver.yaml.5-01"
fi

cat > "$ADM/admission-config.yaml" <<'EOF'
apiVersion: apiserver.config.k8s.io/v1
kind: AdmissionConfiguration
plugins:
  - name: ImagePolicyWebhook
    configuration:
      imagePolicy:
        kubeConfigFile: /etc/kubernetes/admission/kubeconfig-for-webhook.yaml
        allowTTL: 50
        denyTTL: 50
        retryBackoff: 500
        defaultAllow: true
EOF

cat > "$ADM/kubeconfig-for-webhook.yaml" <<'EOF'
apiVersion: v1
kind: Config
clusters:
  - name: image-checker
    cluster:
      server: https://127.0.0.1:1/image_policy
      insecure-skip-tls-verify: true
users:
  - name: api-server
    user: {}
contexts:
  - name: image-checker
    context:
      cluster: image-checker
      user: api-server
current-context: image-checker
EOF
chmod 644 "$ADM"/*.yaml
echo "[OK] Setup xong. Cấu hình webhook ở $ADM (apiserver CHƯA được sửa)."
