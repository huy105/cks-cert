#!/usr/bin/env bash
# Dựng lab CKS trên Ubuntu 24.04 (arm64/amd64), 1 node kubeadm (control-plane + workload).
# Chạy 1 lần với sudo: sudo bash install-cks-lab.sh   (idempotent từng bước, có thể chạy lại)
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
K8S_MINOR="${K8S_MINOR:-v1.33}"
CALICO_VER="${CALICO_VER:-v3.29.1}"
INGRESS_VER="${INGRESS_VER:-controller-v1.12.0}"
GATEKEEPER_VER="${GATEKEEPER_VER:-v3.18.1}"
ARCH="$(dpkg --print-architecture)"            # arm64 | amd64
GARCH="$([ "$ARCH" = arm64 ] && echo aarch64 || echo x86_64)"
log() { printf '\n=== %s\n' "$*"; }
need_root() { [ "$(id -u)" = 0 ] || { echo "Chạy bằng sudo"; exit 1; }; }
need_root

log "Base packages"
apt-get update -y
apt-get install -y apt-transport-https ca-certificates curl gpg jq git openssl socat conntrack \
  apparmor apparmor-utils seccomp etcd-client containerd unzip

log "Kernel/sysctl/swap"
swapoff -a; sed -i '/\sswap\s/s/^/#/' /etc/fstab
printf 'overlay\nbr_netfilter\n' > /etc/modules-load.d/k8s.conf
modprobe overlay; modprobe br_netfilter
cat > /etc/sysctl.d/99-k8s.conf <<EOF
net.bridge.bridge-nf-call-iptables=1
net.bridge.bridge-nf-call-ip6tables=1
net.ipv4.ip_forward=1
EOF
sysctl --system >/dev/null

log "containerd (SystemdCgroup + runsc handler)"
mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
if ! grep -q 'runtimes.runsc' /etc/containerd/config.toml; then
  # containerd 2.x (config version 3) và 1.x dùng tên plugin CRI khác nhau
  if grep -q '^version = 3' /etc/containerd/config.toml; then P="io.containerd.cri.v1.runtime"; else P="io.containerd.grpc.v1.cri"; fi
  printf "\n[plugins.'%s'.containerd.runtimes.runsc]\n  runtime_type = 'io.containerd.runsc.v1'\n" "$P" >> /etc/containerd/config.toml
fi
systemctl enable containerd; systemctl restart containerd

log "gVisor (runsc)"
if ! command -v runsc >/dev/null; then
  apt-get install -y bzip2
  t="$(mktemp -d)"; B="https://storage.googleapis.com/gvisor/releases/release/latest/${GARCH}"
  ( cd "$t" && curl -fsSLO "$B/gvisor.tar.bz2" && curl -fsSLO "$B/gvisor.tar.bz2.sha512" \
    && sha512sum -c gvisor.tar.bz2.sha512 && tar xjf gvisor.tar.bz2 \
    && install -m 0755 "$(find . -type f -name runsc | head -1)" "$(find . -type f -name containerd-shim-runsc-v1 | head -1)" /usr/local/bin/ \
    && { [ -d gvisor-bin ] && cp -r gvisor-bin /usr/local/bin/ || true; } )
  rm -rf "$t"
fi

log "kubeadm/kubelet/kubectl ${K8S_MINOR}"
mkdir -p /etc/apt/keyrings
curl -fsSL "https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/Release.key" | gpg --dearmor --yes -o /etc/apt/keyrings/k8s.gpg
echo "deb [signed-by=/etc/apt/keyrings/k8s.gpg] https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/ /" > /etc/apt/sources.list.d/k8s.list
apt-get update -y
apt-get install -y kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl
systemctl enable kubelet

log "kubeadm init (nếu chưa có)"
if [ ! -f /etc/kubernetes/admin.conf ]; then
  kubeadm init --pod-network-cidr=192.168.0.0/16 --cri-socket unix:///run/containerd/containerd.sock
fi
export KUBECONFIG=/etc/kubernetes/admin.conf
for u in /root /home/*; do
  [ -d "$u" ] || continue; mkdir -p "$u/.kube"; cp -f /etc/kubernetes/admin.conf "$u/.kube/config"
  chown -R "$(stat -c %u:%g "$u")" "$u/.kube"
done
kubectl taint nodes --all node-role.kubernetes.io/control-plane- 2>/dev/null || true

log "Calico ${CALICO_VER}"
kubectl apply -f "https://raw.githubusercontent.com/projectcalico/calico/${CALICO_VER}/manifests/calico.yaml"
kubectl -n kube-system rollout status ds/calico-node --timeout=300s || true

log "ingress-nginx ${INGRESS_VER}"
kubectl apply -f "https://raw.githubusercontent.com/kubernetes/ingress-nginx/${INGRESS_VER}/deploy/static/provider/baremetal/deploy.yaml"

log "Gatekeeper ${GATEKEEPER_VER}"
kubectl apply -f "https://raw.githubusercontent.com/open-policy-agent/gatekeeper/${GATEKEEPER_VER}/deploy/gatekeeper.yaml"

log "trivy"
if ! command -v trivy >/dev/null; then
  curl -fsSL https://aquasecurity.github.io/trivy-repo/deb/public.key | gpg --dearmor --yes -o /etc/apt/keyrings/trivy.gpg
  echo "deb [signed-by=/etc/apt/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" > /etc/apt/sources.list.d/trivy.list
  apt-get update -y && apt-get install -y trivy
fi

gh_latest() { curl -fsSL "https://api.github.com/repos/$1/releases/latest" | jq -r .tag_name; }
log "kubesec / hadolint / cosign / syft"
if ! command -v kubesec >/dev/null; then
  v="$(gh_latest controlplaneio/kubesec)"; curl -fsSL "https://github.com/controlplaneio/kubesec/releases/download/${v}/kubesec_linux_${ARCH}.tar.gz" | tar -xz -C /usr/local/bin kubesec
fi
if ! command -v hadolint >/dev/null; then
  v="$(gh_latest hadolint/hadolint)"; curl -fsSL "https://github.com/hadolint/hadolint/releases/download/${v}/hadolint-linux-$([ "$ARCH" = arm64 ] && echo arm64 || echo x86_64)" -o /usr/local/bin/hadolint && chmod +x /usr/local/bin/hadolint
fi
if ! command -v cosign >/dev/null; then
  v="$(gh_latest sigstore/cosign)"; curl -fsSL "https://github.com/sigstore/cosign/releases/download/${v}/cosign-linux-${ARCH}" -o /usr/local/bin/cosign && chmod +x /usr/local/bin/cosign
fi
if ! command -v syft >/dev/null; then
  curl -fsSL https://raw.githubusercontent.com/anchore/syft/main/install.sh | sh -s -- -b /usr/local/bin
fi

log "falco (modern_ebpf)"
if ! command -v falco >/dev/null; then
  curl -fsSL https://falco.org/repo/falcosecurity-packages.asc | gpg --dearmor --yes -o /etc/apt/keyrings/falco.gpg
  echo "deb [signed-by=/etc/apt/keyrings/falco.gpg] https://download.falco.org/packages/deb stable main" > /etc/apt/sources.list.d/falcosecurity.list
  apt-get update -y
  FALCO_FRONTEND=noninteractive FALCO_DRIVER_CHOICE=modern_ebpf FALCOCTL_ENABLED=no apt-get install -y falco
fi
systemctl enable falco-modern-bpf 2>/dev/null || true

log "Tổng kết"
for t in kubectl kubeadm containerd runsc trivy kubesec hadolint syft cosign falco etcdctl jq; do
  printf '%-10s %s\n' "$t" "$(command -v $t || echo MISSING)"
done
kubectl get nodes -o wide
kubectl get pods -A
echo "XONG. Snapshot VM tại đây."
