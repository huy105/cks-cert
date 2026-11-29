# Bài 1-05: Hardening kubelet (anonymous auth, authorization, read-only port)
**Domain:** Cluster Setup | **Độ khó:** Hard | **Thời gian:** 12 phút | **Chạm mục README:** 1.2, 1.4
**Context/Node:** chạy trên **control-plane node** (hoặc node có kubelet), quyền root. Kubelet config: `/var/lib/kubelet/config.yaml`.

## Đề bài
Kiểm tra kube-bench mục 4.2.x cho thấy kubelet trên node này cấu hình không an toàn. Hãy sửa để:

1. Tắt **anonymous authentication** (`authentication.anonymous.enabled: false`).
2. Authorization mode là **Webhook** (không phải `AlwaysAllow`).
3. Tắt **read-only port** (10255) — `readOnlyPort: 0`.
4. Áp dụng thay đổi (restart kubelet) và đảm bảo node vẫn `Ready`.

Chỉ sửa `/var/lib/kubelet/config.yaml`, không đổi flag trong systemd unit.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 1-05  (tự backup config vào /root/cks-backup/ và đặt trạng thái hỏng)

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/reference/access-authn-authz/kubelet-authn-authz/
- https://kubernetes.io/docs/reference/config-api/kubelet-config.v1beta1/
- `systemctl restart kubelet`, `systemctl status kubelet`

<details><summary>Đáp án</summary>

Trong `/var/lib/kubelet/config.yaml`:
```yaml
authentication:
  anonymous:
    enabled: false
  webhook:
    enabled: true
  x509:
    clientCAFile: /etc/kubernetes/pki/ca.crt
authorization:
  mode: Webhook
readOnlyPort: 0
```
```bash
systemctl daemon-reload && systemctl restart kubelet
kubectl get nodes
curl -sk https://127.0.0.1:10250/pods     # 401 Unauthorized khi đã tắt anonymous
curl -s -m3 http://127.0.0.1:10255/pods   # connection refused
```
Bẫy: quên restart kubelet; `authentication.webhook.enabled` phải để true nếu không token không được xác thực; chỉ sửa `anonymous` mà để `AlwaysAllow` thì mọi request đã xác thực đều được phép; sửa sai YAML làm kubelet không lên -> node NotReady (khôi phục từ `/root/cks-backup/kubelet-config.yaml`).
</details>
