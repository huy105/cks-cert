# Bài 3-01: AppArmor profile deny write + gắn vào Pod
**Domain:** System Hardening | **Độ khó:** Medium | **Thời gian:** 10 phút | **Chạm mục README:** 3.1
**Context/Node:** context hiện tại, namespace `cks-301`. Profile phải nằm trên **worker node** chạy pod (tên node do `setup.sh` in ra và lưu ở annotation `cks-node` của namespace).

**Yêu cầu:** node có AppArmor bật (`apparmor_parser`, `/sys/kernel/security/apparmor`). Nếu không, setup in `[SKIP]`.

## Đề bài
1. Trên node đã chọn, tạo AppArmor profile tên `k8s-deny-write` tại `/etc/apparmor.d/k8s-deny-write` với yêu cầu:
   - cho phép thao tác file bình thường, network và capability mặc định;
   - **chặn ghi** vào `/tmp` và mọi thứ bên trong.
2. Load profile ở chế độ **enforce** trên node.
3. Tạo Pod `secure-app` trong namespace `cks-301`: image `busybox:1.36`, command `sleep 3600`, container tên `app`, chạy trên đúng node đó (`nodeName`), dùng profile `k8s-deny-write` (type `Localhost`).
4. Kết quả: `kubectl exec secure-app -- touch /tmp/x` báo `Permission denied`, nhưng ghi vào `/root` vẫn được.

**Truy cập node:** nếu ssh được thì ssh vào node. Nếu không, `setup.sh` đã tạo sẵn Pod đặc quyền `node-helper` (hostPath `/` mount ở `/host`, hostNetwork, hostPID). Vào node bằng:
```
kubectl -n cks-301 exec -it node-helper -- chroot /host bash   # nếu node không có bash thì dùng sh
```

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 3-01

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/tutorials/security/apparmor/ (✅ mở được khi thi)
- Mỗi rule AppArmor kết thúc bằng dấu `,`; `**` = đệ quy. Kiểm tra bằng `aa-status` hoặc `cat /sys/kernel/security/apparmor/profiles`.
- Pod đã có `nodeName` thì scheduler bỏ qua; profile phải được load TRƯỚC khi tạo pod.

<details><summary>Đáp án</summary>

Trên node:
```
cat > /etc/apparmor.d/k8s-deny-write <<'EOF'
#include <tunables/global>
profile k8s-deny-write flags=(attach_disconnected) {
  #include <abstractions/base>
  file,
  network,
  capability,
  signal (receive) peer=runc,
  deny /tmp/** w,
}
EOF
apparmor_parser -r -q /etc/apparmor.d/k8s-deny-write
aa-status | grep k8s-deny-write
```
Pod (thay `<NODE>`):
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secure-app
  namespace: cks-301
spec:
  nodeName: <NODE>
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep","3600"]
    securityContext:
      appArmorProfile:
        type: Localhost
        localhostProfile: k8s-deny-write
```
(Cách cũ: annotation `container.apparmor.security.beta.kubernetes.io/app: localhost/k8s-deny-write`.)

Bẫy: thiếu `signal (receive) peer=runc,` thì pod chạy bình thường nhưng KHÔNG xoá được (kẹt `Terminating`, kernel log `DENIED operation="signal"`) trên node Ubuntu 22.04+/24.04, vì runc cũng bị AppArmor confine; tên trong `localhostProfile` là tên khai báo sau từ khóa `profile` trong file, KHÔNG phải tên file; quên `nodeName`/profile chưa load trên node chạy pod thì pod không start; thiếu dấu `,` thì `apparmor_parser` báo lỗi.
</details>
