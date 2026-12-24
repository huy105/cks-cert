# Bài 3-05: Sửa AppArmor profile hỏng, chặn network cho Pod
**Domain:** System Hardening | **Độ khó:** Hard | **Thời gian:** 12 phút | **Chạm mục README:** 3.1
**Context/Node:** context hiện tại, namespace `cks-305`. Profile nằm trên **worker node** chạy pod (annotation `cks-node` của namespace, `setup.sh` in ra tên node).

**Yêu cầu:** node có AppArmor bật. Nếu không, setup in `[SKIP]`.

## Đề bài
Đội bảo mật để lại file profile `/etc/apparmor.d/k8s-no-net` trên node nhưng nó không load được, nên Pod `broken-app` (namespace `cks-305`, container `app`) không start (trạng thái Failed/Blocked vì AppArmor).

Profile phải làm đúng như sau: cho phép file/capability/network bình thường, nhưng **cấm tạo socket TCP** (IPv4 và IPv6).

1. Sửa `/etc/apparmor.d/k8s-no-net` (có hơn 1 lỗi) rồi load ở chế độ enforce. Tên profile phải là `k8s-no-net`, vì Pod đang tham chiếu tên đó (không sửa phần tham chiếu trong Pod).
2. Tạo lại Pod `broken-app` (pod không sửa tại chỗ được; manifest gốc ở `$HOME/cks-305/broken-app.yaml`, hoặc `kubectl get pod broken-app -o yaml`) để nó **Running**.
3. Kết quả: trong pod `nc -z -w 3 <ClusterIP kubernetes> 443` thất bại, nhưng ghi file (`touch /tmp/x`) vẫn được.

**Truy cập node:** ssh, hoặc Pod đặc quyền `node-helper` (hostPath `/` ở `/host`, hostNetwork, hostPID):
```
kubectl -n cks-305 exec -it node-helper -- chroot /host sh
```

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 3-05

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/tutorials/security/apparmor/ (✅)
- `apparmor_parser -r /etc/apparmor.d/k8s-no-net` in lỗi kèm số dòng. Đọc kỹ tên sau từ khoá `profile`.
- Deny network cú pháp: `deny network inet stream,`.

<details><summary>Đáp án</summary>

Nội dung file đúng:
```
abi <abi/3.0>,
#include <tunables/global>
profile k8s-no-net flags=(attach_disconnected) {
  #include <abstractions/base>
  file,
  network,
  capability,
  signal (receive) peer=runc,
  deny network inet stream,
  deny network inet6 stream,
}
```
Lỗi trong file gốc: (1) tên profile `k8s-no-network` không khớp `k8s-no-net` mà Pod tham chiếu; (2) dòng `deny network inet stream` thiếu dấu `,`.
```
apparmor_parser -r -q /etc/apparmor.d/k8s-no-net
cat /sys/kernel/security/apparmor/profiles | grep k8s-no-net
kubectl -n cks-305 delete pod broken-app
kubectl apply -f ~/cks-305/broken-app.yaml
```
`abi <abi/3.0>,` khai báo ABI (bộ tính năng policy) mà profile được viết theo, để `apparmor_parser` biên dịch đúng định dạng kernel hiểu; file ABI nằm ở `/etc/apparmor.d/abi/`. Không khai báo thì parser dùng ABI mặc định (4.0, cần `network_v9`), kernel chỉ có `network_v8` sẽ bỏ qua rule network mà không báo lỗi.

Bẫy: trên node Ubuntu 24.04 (kernel chỉ có `network_v8`) thiếu dòng `abi <abi/3.0>,` ở đầu file thì profile load OK, pod Running nhưng rule `deny network inet stream` KHÔNG được enforce (pod vẫn nối được mạng, kernel log không có DENIED); thiếu `signal (receive) peer=runc,` thì pod kẹt `Terminating` khi xoá (`DENIED operation="signal"`). Pod gắn `nodeName` bị kubelet từ chối vĩnh viễn (Failed) khi profile chưa load; load xong vẫn phải xoá và tạo lại pod. `deny` đặt trước/sau `network,` đều được vì deny luôn thắng.
</details>
