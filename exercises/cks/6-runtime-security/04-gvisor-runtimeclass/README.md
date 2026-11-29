# Bài 6-04: Sửa RuntimeClass gVisor
**Domain:** Monitoring, Logging & Runtime Security | **Độ khó:** Medium | **Thời gian:** 10 phút | **Chạm mục README:** 6.4
**Context/Node:** context hiện tại, namespace `cks-604`.
**Yêu cầu:** node chạy pod đã cài gVisor (`runsc`) và containerd có runtime handler `runsc`. Thiếu thì `setup.sh` in hướng dẫn cài và exit 3.

## Đề bài
Team đã cấu hình sandbox gVisor trên node nhưng deployment chạy code không tin cậy vẫn không lên được.

1. Deployment `sandboxed-app` (namespace `cks-604`) dùng `runtimeClassName: gvisor` nhưng pod kẹt ở `ContainerCreating`. Tìm nguyên nhân và sửa để RuntimeClass `gvisor` trỏ đúng tới handler `runsc` của containerd.
2. Sau khi sửa, `sandboxed-app` phải chạy ổn (Ready) và thực sự chạy trong gVisor (`dmesg` trong pod hiển thị gVisor).
3. Deployment `normal-app` phải tiếp tục chạy bằng runtime mặc định (không có `runtimeClassName`).

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 6-04

## Verify
`bash verify.sh`

## Gợi ý
- `kubectl describe pod` xem event `FailedCreatePodSandBox`.
- Field `handler` của RuntimeClass là immutable.
- https://kubernetes.io/docs/concepts/containers/runtime-class/

<details><summary>Đáp án</summary>

Nguyên nhân: RuntimeClass `gvisor` có `handler: runsc-wrong`, containerd không có runtime này. `handler` không sửa được nên phải xoá và tạo lại:
```bash
kubectl delete runtimeclass gvisor
cat <<EOF | kubectl apply -f -
apiVersion: node.k8s.io/v1
kind: RuntimeClass
metadata: {name: gvisor}
handler: runsc
EOF
kubectl -n cks-604 rollout restart deploy/sandboxed-app
kubectl -n cks-604 exec deploy/sandboxed-app -- dmesg | grep -i gvisor
```
Bẫy: `kubectl edit runtimeclass` bị từ chối vì field immutable; pod cũ không tự đổi sandbox nên cần rollout restart. Nếu chỉ một số node có runsc thì thêm `scheduling.nodeSelector` vào RuntimeClass.
</details>
