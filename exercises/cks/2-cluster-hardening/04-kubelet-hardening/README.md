# Bài 2-04: Hardening kubelet (anonymous, Webhook, readOnlyPort)
**Domain:** Cluster Hardening | **Độ khó:** Medium | **Thời gian:** 10 phút | **Chạm mục README:** 2.3
**Context/Node:** chạy trên **node control-plane** (kubeadm, quyền root); kubelet config tại `/var/lib/kubelet/config.yaml`

## Đề bài
Kubelet trên node này đang bị cấu hình không an toàn (setup đã cố ý đặt sẵn). Sửa `/var/lib/kubelet/config.yaml` để:

1. Tắt truy cập ẩn danh: `authentication.anonymous.enabled: false`.
2. Uỷ quyền qua API server: `authorization.mode: Webhook`.
3. Đóng port chỉ-đọc không xác thực: `readOnlyPort: 0`.
4. Restart kubelet, kubelet phải `active (running)` và node phải `Ready`.

Setup đã backup file gốc vào `/root/cks-backup/kubelet-config.yaml.cks-204`.

**Yêu cầu:** node kubeadm, quyền root, systemd.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 2-04

## Verify
`bash verify.sh`

## Gợi ý
- Sau khi sửa: `systemctl daemon-reload && systemctl restart kubelet`; lỗi thì `journalctl -u kubelet -f`.
- Kiểm tra hành vi: `curl -sk https://127.0.0.1:10250/pods` (kỳ vọng 401) và port 10255.
- https://kubernetes.io/docs/reference/access-authn-authz/kubelet-authn-authz/

<details><summary>Đáp án</summary>

Trong `/var/lib/kubelet/config.yaml` (khoá cấp cao nhất, đúng thụt lề):
```yaml
authentication:
  anonymous:
    enabled: false
  webhook:
    enabled: true
authorization:
  mode: Webhook
readOnlyPort: 0
```
```bash
systemctl daemon-reload
systemctl restart kubelet
systemctl status kubelet
curl -sk -o /dev/null -w '%{http_code}\n' https://127.0.0.1:10250/pods   # 401
```
Bẫy: `readOnlyPort` nằm ở cấp cao nhất (không nằm dưới `authentication`); để `authorization.mode: AlwaysAllow` thì cả khi tắt anonymous, ai có credential hợp lệ vẫn làm được mọi thứ trên kubelet; đừng tắt `authentication.webhook.enabled` vì như vậy apiserver/metrics không xác thực được token. Nếu kubelet không lên, thường do sai thụt lề YAML - khôi phục từ backup.
</details>
