# Bài 3-07: Sửa seccomp Localhost profile hỏng
**Domain:** System Hardening | **Độ khó:** Hard | **Thời gian:** 15 phút | **Chạm mục README:** 3.2
**Context/Node:** context hiện tại, namespace `cks-307`. Thao tác thật làm trên **node** (tên node do `setup.sh` in ra, lưu ở annotation `cks-node` của namespace).

## Đề bài
Pod `locked-app` trong namespace `cks-307` không khởi động được. Nó phải dùng seccomp profile `/var/lib/kubelet/seccomp/profiles/restrict-fs.json` (trên node), nhưng cả Pod lẫn profile đều đang sai.

Sửa để đạt:
1. Pod `locked-app` (container `app`, image `busybox:1.36`, giữ nguyên command) ở trạng thái `Running`, dùng seccomp type `Localhost` với file profile trên. Không dùng `Unconfined`/`RuntimeDefault`/`privileged`.
2. Profile chặn các syscall `mkdir`, `mkdirat`, `symlink`, `symlinkat` bằng `SCMP_ACT_ERRNO` (lỗi `Operation not permitted`).
3. Mọi syscall khác vẫn được phép.

**Truy cập node:** ssh vào node, hoặc dùng Pod đặc quyền `node-helper` (setup đã tạo, hostPath `/` ở `/host`, hostNetwork, hostPID):
```
kubectl -n cks-307 exec -it node-helper -- chroot /host sh
```

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 3-07

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/tutorials/security/seccomp/ (✅ mở được khi thi)
- Bắt đầu bằng `kubectl -n cks-307 describe pod locked-app`, sửa xong lỗi này sẽ lộ lỗi tiếp theo. Kiểm tra JSON bằng `jq . <file>`.
- Profile chỉ được đọc lúc **tạo container**.

<details><summary>Đáp án</summary>

Lỗi 1: `localhostProfile: restrict-fs.json` sai (đường dẫn tương đối so với `/var/lib/kubelet/seccomp/`, phải là `profiles/restrict-fs.json`).
Lỗi 2: JSON thừa dấu phẩy. Lỗi 3: `SCMP_ACT_DENY` không tồn tại. Lỗi 4: logic ngược (default ERRNO, allow mkdir). Lỗi 5: thiếu `mkdirat`.

Trên node:
```
cat > /var/lib/kubelet/seccomp/profiles/restrict-fs.json <<'EOF'
{
  "defaultAction": "SCMP_ACT_ALLOW",
  "syscalls": [
    { "names": ["mkdir","mkdirat","symlink","symlinkat"], "action": "SCMP_ACT_ERRNO" }
  ]
}
EOF
jq . /var/lib/kubelet/seccomp/profiles/restrict-fs.json
```
Tạo lại Pod (field seccomp không sửa được trên pod đang có):
```
kubectl -n cks-307 get pod locked-app -o yaml > pod.yaml
sed -i 's#localhostProfile: restrict-fs.json#localhostProfile: profiles/restrict-fs.json#' pod.yaml
kubectl replace --force -f pod.yaml
kubectl -n cks-307 exec locked-app -- mkdir /tmp/d      # Operation not permitted
```
Bẫy: sửa file sau khi pod đã chạy thì không có tác dụng, phải tạo lại pod; `defaultAction: SCMP_ACT_ERRNO` mà allow-list thiếu syscall thì runtime không start nổi container; chỉ chặn `mkdir` mà quên `mkdirat` thì chương trình khác vẫn tạo được thư mục.
</details>
