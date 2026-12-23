# Bài 5-08: ValidatingAdmissionPolicy kiểm soát image (registry + tag/digest)
**Domain:** 5 Supply Chain Security | **Độ khó:** Medium | **Thời gian:** 12 phút | **Chạm mục README:** 5.3
**Context/Node:** context hiện tại, namespace `cks-508`.

## Đề bài
Không dùng Gatekeeper/Kyverno/webhook. Tạo `ValidatingAdmissionPolicy` tên **`cks-508-image-policy`** và binding tên **`cks-508-image-policy-binding`** (action `Deny`) để khi **tạo hoặc cập nhật Pod**, mọi image của `containers` **và** `initContainers` phải:
1. Bắt đầu bằng `registry.k8s.io/` hoặc `docker.io/library/` (tên ngắn như `nginx:1.25-alpine` bị từ chối).
2. Pin bằng digest (`@sha256:...`), hoặc có tag khác `latest` (không ghi tag cũng bị từ chối).

Policy chỉ được áp dụng cho namespace `cks-508`; các namespace khác không bị ảnh hưởng.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 5-08

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/reference/access-authn-authz/validating-admission-policy/
- Namespace nào cũng có label `kubernetes.io/metadata.name`.
- Thử nhanh: `kubectl -n cks-508 run t --image=nginx --dry-run=server`.

<details><summary>Đáp án</summary>

```yaml
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicy
metadata:
  name: cks-508-image-policy
spec:
  failurePolicy: Fail
  matchConstraints:
    resourceRules:
    - apiGroups: [""]
      apiVersions: ["v1"]
      operations: ["CREATE", "UPDATE"]
      resources: ["pods"]
  variables:
  - name: images
    expression: >-
      object.spec.containers.map(c, c.image) +
      object.spec.?initContainers.orValue([]).map(c, c.image)
  validations:
  - expression: >-
      variables.images.all(i, i.startsWith('registry.k8s.io/') || i.startsWith('docker.io/library/'))
    message: "image phải từ registry.k8s.io/ hoặc docker.io/library/"
  - expression: >-
      variables.images.all(i, i.contains('@sha256:') || (i.matches(':[^:/]+$') && !i.endsWith(':latest')))
    message: "image phải pin digest hoặc tag khác latest"
---
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicyBinding
metadata:
  name: cks-508-image-policy-binding
spec:
  policyName: cks-508-image-policy
  validationActions: ["Deny"]
  matchResources:
    namespaceSelector:
      matchLabels:
        kubernetes.io/metadata.name: cks-508
```
Bẫy: quên `initContainers` (field optional, phải dùng `has()` hoặc `?`/`orValue`); quên `UPDATE`; binding thiếu `namespaceSelector` làm chặn cả cluster; `startsWith('registry.k8s.io')` thiếu dấu `/` cho phép `registry.k8s.io.evil.com`; policy mới tạo cần vài giây mới có hiệu lực.
Mở rộng: ephemeral container đi qua subresource `pods/ephemeralcontainers`, muốn chặn thì thêm vào `resources` và biểu thức.
</details>
