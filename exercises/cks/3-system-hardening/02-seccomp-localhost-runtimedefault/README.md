# Bài 3-02: Seccomp Localhost profile + RuntimeDefault
**Domain:** System Hardening | **Độ khó:** Medium | **Thời gian:** 12 phút | **Chạm mục README:** 3.2
**Context/Node:** context hiện tại, namespace `cks-302`. Profile JSON phải nằm trên **worker node** chạy pod (tên node do `setup.sh` in ra, lưu ở annotation `cks-node` của namespace).

## Đề bài
Phần A (viết từ đầu):
1. Trên node đã chọn, tạo file seccomp profile `/var/lib/kubelet/seccomp/profiles/deny-chmod.json`: mặc định **cho phép** mọi syscall, nhưng trả lỗi (`SCMP_ACT_ERRNO`) cho `chmod`, `fchmod`, `fchmodat`.
2. Tạo Pod `seccomp-app` trong `cks-302`: image `busybox:1.36`, command `sleep 3600`, container `app`, chạy trên đúng node đó (`nodeName`), dùng profile trên (type `Localhost`).
3. Kết quả: trong pod `touch /tmp/f` thành công, `chmod 777 /tmp/f` bị `Operation not permitted`.

Phần B (sửa cái đang hỏng):
4. Deployment `web` trong `cks-302` đang chạy với seccomp `Unconfined`. Sửa để **toàn bộ pod** dùng `RuntimeDefault` (đặt ở cấp pod). Không đổi image/replicas; deployment phải rollout xong.

**Truy cập node:** ssh vào node, hoặc dùng Pod đặc quyền `node-helper` (setup đã tạo, hostPath `/` ở `/host`):
```
kubectl -n cks-302 exec -it node-helper -- chroot /host sh
```

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 3-02

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/tutorials/security/seccomp/ và https://kubernetes.io/docs/reference/node/seccomp/ (✅)
- `localhostProfile` là đường dẫn TƯƠNG ĐỐI so với `/var/lib/kubelet/seccomp/` (vd `profiles/deny-chmod.json`).
- Kiểm tra: `kubectl exec <pod> -- grep Seccomp /proc/1/status` (`2` = filtered, `0` = Unconfined).

<details><summary>Đáp án</summary>

Trên node:
```
mkdir -p /var/lib/kubelet/seccomp/profiles
cat > /var/lib/kubelet/seccomp/profiles/deny-chmod.json <<'EOF'
{
  "defaultAction": "SCMP_ACT_ALLOW",
  "syscalls": [
    { "names": ["chmod","fchmod","fchmodat"], "action": "SCMP_ACT_ERRNO" }
  ]
}
EOF
```
Pod:
```yaml
apiVersion: v1
kind: Pod
metadata: {name: seccomp-app, namespace: cks-302}
spec:
  nodeName: <NODE>
  securityContext:
    seccompProfile:
      type: Localhost
      localhostProfile: profiles/deny-chmod.json
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep","3600"]
```
Deployment:
```
kubectl -n cks-302 patch deploy web --type=json -p='[{"op":"replace","path":"/spec/template/spec/securityContext/seccompProfile","value":{"type":"RuntimeDefault"}}]'
```
(hoặc `kubectl edit`; nếu cũng có seccompProfile ở cấp container thì phải sửa cả đó.)

Bẫy: file sai đường dẫn/sai tên -> pod `CreateContainerConfigError`; `localhostProfile` không được bắt đầu bằng `/var/lib/kubelet/seccomp/`; pod không có `nodeName` có thể lên node không có file.
</details>
