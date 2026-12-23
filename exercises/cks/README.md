# CKS Exercises (46 bài: domain 1–2 có 5 bài, domain 3–6 có 9 bài)

Mỗi bài có: `README.md` (đề), `setup.sh` (dựng đề trên cluster có sẵn), `verify.sh` (chấm), `cleanup.sh` (dọn).
Quy ước chi tiết: [CONVENTIONS.md](CONVENTIONS.md). Script chạy bằng bash (Linux/WSL/control-plane), **chưa được chạy thử trên cluster thật** — nếu script lỗi thì sửa theo môi trường của bạn.

```bash
./run.sh list                 # xem toàn bộ bài
./run.sh setup 3-01           # dựng đề (domain 3, bài 01) -> đọc README bài đó
./run.sh verify 3-01          # chấm điểm
./run.sh cleanup 3-01         # dọn
./run.sh random [domain]      # bốc ngẫu nhiên 1 bài, setup + in đề
```

Lệnh cho agent: "chạy `./run.sh setup <id>` rồi đưa đề trong README của bài (bỏ phần `<details>` đáp án)".
Exit code: `0` ok, `3` thiếu tool/CRD (script in hướng dẫn cài), `[SKIP]` nếu không phải control-plane.

| ID | Bài | Độ khó | Yêu cầu |
|---|---|---|---|
| 1-01 | NetworkPolicy default-deny + allow | Easy | CNI có netpol |
| 1-02 | NetworkPolicy AND/OR fix | Medium | CNI có netpol |
| 1-03 | Chặn metadata endpoint | Easy | CNI có netpol |
| 1-04 | Ingress TLS | Medium | openssl |
| 1-05 | Kubelet hardening | Hard | root trên node |
| 2-01 | RBAC least-privilege | Medium | |
| 2-02 | SA automount + gỡ cluster-admin | Medium | |
| 2-03 | kube-apiserver hardening | Hard | root control-plane |
| 2-04 | Kubelet hardening (trùng chủ đề 1-05) | Medium | root trên node |
| 2-05 | kubeadm upgrade plan (mô phỏng) | Easy | kubeadm |
| 3-01 | AppArmor deny write | Medium | node có AppArmor |
| 3-02 | Seccomp Localhost/RuntimeDefault | Medium | |
| 3-03 | SecurityContext hardening | Easy | |
| 3-04 | Linux node hardening | Hard | systemd |
| 3-05 | Sửa AppArmor profile hỏng | Hard | node có AppArmor |
| 3-06 | Process lạ mở port trên node | Medium | systemd |
| 3-07 | Sửa seccomp profile hỏng | Hard | |
| 3-08 | Chặn kernel module + sysctl | Medium | root trên node |
| 3-09 | Docker daemon hardening (file giả lập) | Medium | jq trên node |
| 4-01 | Pod Security Admission restricted | Medium | |
| 4-02 | Gatekeeper allowed repos | Hard | Gatekeeper |
| 4-03 | ValidatingAdmissionPolicy (CEL) | Medium | K8s ≥1.30 |
| 4-04 | Secrets volume + RBAC | Easy | |
| 4-05 | Trivy xoá image lỗ hổng | Medium | trivy |
| 4-06 | Istio mTLS STRICT | Medium | Istio |
| 4-07 | Tự viết Rego Gatekeeper | Hard | Gatekeeper |
| 4-08 | Cô lập multi-tenant | Medium | CNI có netpol |
| 4-09 | ServiceAccount token + TLS secret | Medium | |
| 5-01 | ImagePolicyWebhook | Hard | root control-plane |
| 5-02 | Gatekeeper K8sAllowedRepos | Medium | Gatekeeper |
| 5-03 | Static analysis (kubesec/hadolint) | Medium | kubesec, hadolint |
| 5-04 | SBOM + pin digest | Easy | syft hoặc trivy |
| 5-05 | cosign sign/verify blob | Medium | cosign |
| 5-06 | SBOM tìm package trong image | Hard | trivy/syft |
| 5-07 | Trivy config + tìm CVE | Medium | trivy |
| 5-08 | ValidatingAdmissionPolicy cho image | Medium | K8s ≥1.30 |
| 5-09 | Kiểm tra checksum binary | Easy | |
| 6-01 | Sửa rule Falco | Medium | falco |
| 6-02 | Audit policy | Hard | root control-plane |
| 6-03 | etcd encryption at rest | Hard | etcdctl, control-plane |
| 6-04 | gVisor RuntimeClass | Medium | runsc |
| 6-05 | Pod đáng ngờ (xmrig) + hardening | Medium | |
| 6-06 | Viết rule Falco + output format | Hard | falco |
| 6-07 | Điều tra audit log | Medium | jq (tuỳ chọn) |
| 6-08 | Immutable containers | Medium | |
| 6-09 | Tìm process đọc /dev/mem | Hard | falco |

**Lưu ý:** 1-05 và 2-04 cùng chủ đề kubelet. Mục 6.5 (chặn exec/attach) không có bài riêng, chỉ được chạm trong 2-01.
