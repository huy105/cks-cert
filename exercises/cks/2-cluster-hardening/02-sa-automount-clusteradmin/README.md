# Bài 2-02: Gỡ cluster-admin khỏi ServiceAccount + tắt automount token
**Domain:** Cluster Hardening | **Độ khó:** Medium | **Thời gian:** 10 phút | **Chạm mục README:** 2.2, 2.1
**Context/Node:** dùng context hiện tại, namespace `cks-202`

## Đề bài
Trong namespace `cks-202`, Deployment `web` chạy bằng ServiceAccount `app-sa`. Ứng dụng này không hề gọi Kubernetes API, nhưng `app-sa` lại đang được cấp quyền `cluster-admin` qua một ClusterRoleBinding.

1. Tìm và xoá ClusterRoleBinding cấp `cluster-admin` cho `app-sa` (tên bắt đầu bằng `cks202-`). Không được xoá ServiceAccount `app-sa`.
2. Đặt `automountServiceAccountToken: false` cho ServiceAccount `app-sa` **và** ServiceAccount `default` trong `cks-202`.
3. Đảm bảo Deployment `web` (2 replicas) vẫn chạy bình thường bằng `app-sa`, nhưng các Pod đang chạy **không còn** token ServiceAccount được mount.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 2-02

## Verify
`bash verify.sh`

## Gợi ý
- `kubectl get clusterrolebinding -o wide | grep app-sa`
- Sửa ServiceAccount không ảnh hưởng Pod đang chạy - Pod phải được tạo lại.
- https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/

<details><summary>Đáp án</summary>

```bash
kubectl get clusterrolebinding -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.subjects[*].name}{"\n"}{end}' | grep app-sa
kubectl delete clusterrolebinding cks202-app-admin

kubectl patch serviceaccount app-sa  -n cks-202 -p '{"automountServiceAccountToken": false}'
kubectl patch serviceaccount default -n cks-202 -p '{"automountServiceAccountToken": false}'

kubectl rollout restart deployment web -n cks-202
kubectl rollout status deployment web -n cks-202
```
Bẫy: chỉ patch ServiceAccount mà quên `rollout restart` thì Pod cũ vẫn còn token. Có thể đặt thêm `spec.template.spec.automountServiceAccountToken: false` trong Deployment (cấp Pod ưu tiên hơn cấp SA), nhưng đề yêu cầu cả SA phải được sửa.
</details>
