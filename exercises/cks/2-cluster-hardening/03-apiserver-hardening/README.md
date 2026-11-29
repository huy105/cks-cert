# Bài 2-03: Hardening kube-apiserver (profiling, TLS, admission)
**Domain:** Cluster Hardening | **Độ khó:** Hard | **Thời gian:** 12 phút | **Chạm mục README:** 2.3
**Context/Node:** chạy trên node **control-plane** (kubeadm, quyền root). Namespace phụ `cks-203` chỉ dùng cho verify.

## Đề bài
Sửa static Pod manifest `/etc/kubernetes/manifests/kube-apiserver.yaml` để đạt đủ các yêu cầu:

1. Tắt profiling: `--profiling=false`.
2. Chỉ cho phép TLS 1.2 trở lên: `--tls-min-version=VersionTLS12`.
3. Bật thêm admission plugin `AlwaysPullImages` **mà vẫn giữ** `NodeRestriction` (chỉ có **một** flag `--enable-admission-plugins`).
4. kube-apiserver phải khởi động lại và hoạt động bình thường sau khi sửa (`kubectl get nodes` chạy được).

Setup đã sao lưu manifest gốc vào `/root/cks-backup/kube-apiserver.yaml.cks-203`.

**Yêu cầu:** chạy trên control-plane với quyền root.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 2-03

## Verify
`bash verify.sh`

## Gợi ý
- Sửa xong, kubelet tự tạo lại Pod; theo dõi bằng `watch crictl ps` hoặc `kubectl get pod -n kube-system`.
- Nếu apiserver không lên: `crictl logs <id>` / `journalctl -u kubelet`. Có sẵn bản backup để khôi phục.
- https://kubernetes.io/docs/reference/command-line-tools-reference/kube-apiserver/

<details><summary>Đáp án</summary>

```bash
cp /etc/kubernetes/manifests/kube-apiserver.yaml /root/cks-backup/kube-apiserver.yaml.mine
vi /etc/kubernetes/manifests/kube-apiserver.yaml
```
Trong `spec.containers[0].command`:
```yaml
    - --profiling=false
    - --tls-min-version=VersionTLS12
    - --enable-admission-plugins=NodeRestriction,AlwaysPullImages
```
Chờ apiserver lên lại (`kubectl get nodes` có thể lỗi vài chục giây).

Bẫy thường gặp:
- Khai báo thêm dòng `--enable-admission-plugins` thứ hai (hoặc chỉ ghi `AlwaysPullImages`) làm mất `NodeRestriction`.
- Đặt file backup bên trong `/etc/kubernetes/manifests/` làm kubelet chạy thêm một static Pod lạ - luôn backup ra thư mục khác.
- `--anonymous-auth=false` trên cụm kubeadm có thể làm probe `/livez` của apiserver thất bại và vào crash loop (probe dùng truy cập ẩn danh); chỉ tắt khi đề yêu cầu và hiểu rõ hậu quả.
- `EventRateLimit` cần thêm `--admission-control-config-file` và volume mount, không chỉ thêm tên plugin.
</details>
