#!/usr/bin/env bash
# Setup bài 2-05: tạo thư mục làm việc + mẫu đáp án (mô phỏng, không nâng thật)
set -u
D=/tmp/cks-205

if ! command -v kubeadm >/dev/null 2>&1; then
  echo "Thiếu kubeadm. Cài: apt-get install -y kubeadm (hoặc chạy trên node control-plane kubeadm)."
  exit 3
fi

mkdir -p "$D"

cat > "$D/steps.txt" <<'EOF'
A  kubectl drain <node> --ignore-daemonsets
B  nâng gói kubeadm (apt-get install -y kubeadm=<version>)
C  kubeadm upgrade plan
D  kubeadm upgrade apply v<version>
E  nâng gói kubelet và kubectl
F  systemctl daemon-reload && systemctl restart kubelet
G  kubectl uncordon <node>
H  kubeadm upgrade node
EOF

# ghi lại trạng thái ban đầu để verify chắc chắn không ai nâng thật
kubectl version 2>/dev/null | awk '/Server Version/{print $3}' > "$D/.initial_version"

[ -f "$D/answers.env" ] || cat > "$D/answers.env" <<'EOF'
CP_VERSION=
KUBEADM_VERSION=
NODE_COUNT=
TARGET_VERSION=
SKIP_MINOR=
CP_ORDER=
WORKER_ORDER=
EOF

echo "Setup xong: $D/steps.txt (mã bước), $D/answers.env (điền đáp án), $D/plan.txt (lưu output upgrade plan)."
