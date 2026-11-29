# Bài 2-01: Siết Role thừa quyền (wildcard, exec, secrets)
**Domain:** Cluster Hardening | **Độ khó:** Medium | **Thời gian:** 8 phút | **Chạm mục README:** 2.1
**Context/Node:** dùng context hiện tại, namespace `cks-201`

## Đề bài
Trong namespace `cks-201`, ServiceAccount `dev-sa` được gắn Role `dev-role` thông qua RoleBinding `dev-binding`. Role này hiện được viết bằng wildcard nên cấp quá nhiều quyền (đọc Secret, `exec` vào Pod, xoá Pod...).

Sửa **Role `dev-role` tại chỗ** (giữ nguyên tên Role và RoleBinding, không tạo Role mới) theo nguyên tắc least-privilege, để `dev-sa` chỉ có đúng các quyền sau trong `cks-201`:

- `get`, `list`, `watch` trên `pods`
- `get` trên `pods/log`
- `get`, `list` trên `configmaps`

Không được còn quyền nào khác (đặc biệt: `pods/exec`, `pods/portforward`, `secrets`, `delete`/`create` bất kỳ resource nào). Role không được chứa ký tự `*`.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 2-01

## Verify
`bash verify.sh`

## Gợi ý
- `kubectl auth can-i --list --as=system:serviceaccount:cks-201:dev-sa -n cks-201`
- Subresource (`pods/log`) phải khai riêng trong `resources`.
- https://kubernetes.io/docs/reference/access-authn-authz/rbac/

<details><summary>Đáp án</summary>

`kubectl edit role dev-role -n cks-201` và thay `rules` bằng:
```yaml
rules:
  - apiGroups: [""]
    resources: ["pods"]
    verbs: ["get", "list", "watch"]
  - apiGroups: [""]
    resources: ["pods/log"]
    verbs: ["get"]
  - apiGroups: [""]
    resources: ["configmaps"]
    verbs: ["get", "list"]
```
Kiểm tra: `kubectl auth can-i --list --as=system:serviceaccount:cks-201:dev-sa -n cks-201`. Bẫy: `resources: ["pods"]` KHÔNG bao gồm `pods/exec` hay `pods/log` - subresource phải khai riêng; ngược lại `resources: ["*"]` bao gồm cả subresource.
</details>
