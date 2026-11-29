# Bài 4-03: ValidatingAdmissionPolicy (CEL) bảo vệ Deployment
**Domain:** Minimize Microservice Vulnerabilities | **Độ khó:** Medium | **Thời gian:** 15 phút | **Chạm mục README:** 4.3
**Context/Node:** dùng context hiện tại (K8s >= 1.30, API `admissionregistration.k8s.io/v1`), namespace `cks-403`

## Đề bài
Không dùng Gatekeeper; dùng **ValidatingAdmissionPolicy** (CEL) built-in.

1. Tạo `ValidatingAdmissionPolicy` tên `cks403-deploy-guard`, áp dụng cho `Deployment` (apps/v1) ở thao tác CREATE và UPDATE, `failurePolicy: Fail`, gồm 3 validation:
   - `spec.replicas` phải `<= 3`;
   - **mọi** container trong pod template phải khai báo `resources.limits` có cả `cpu` và `memory`;
   - không container nào được dùng image kết thúc bằng `:latest`.
   Mỗi validation có `message` rõ ràng.
2. Tạo `ValidatingAdmissionPolicyBinding` tên `cks403-deploy-guard-binding` gắn policy trên với **chỉ namespace `cks-403`** (dùng `namespaceSelector` theo label `kubernetes.io/metadata.name`), `validationActions: [Deny]`.
3. Namespace `cks-403-other` không bị ảnh hưởng.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 4-03

## Verify
`bash verify.sh`

## Gợi ý
- Policy không có hiệu lực nếu thiếu Binding.
- Biến `object` là Deployment; dùng `.all(c, ...)`, `has(...)`, `'cpu' in c.resources.limits`, `endsWith`.
- https://kubernetes.io/docs/reference/access-authn-authz/validating-admission-policy/

<details><summary>Đáp án</summary>

```yaml
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicy
metadata:
  name: cks403-deploy-guard
spec:
  failurePolicy: Fail
  matchConstraints:
    resourceRules:
    - apiGroups: ["apps"]
      apiVersions: ["v1"]
      operations: ["CREATE", "UPDATE"]
      resources: ["deployments"]
  validations:
  - expression: "object.spec.replicas <= 3"
    message: "replicas không được vượt quá 3"
  - expression: >-
      object.spec.template.spec.containers.all(c,
        has(c.resources.limits) && 'cpu' in c.resources.limits && 'memory' in c.resources.limits)
    message: "mọi container phải khai báo limits cpu và memory"
  - expression: "object.spec.template.spec.containers.all(c, !c.image.endsWith(':latest'))"
    message: "không dùng image tag :latest"
---
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicyBinding
metadata:
  name: cks403-deploy-guard-binding
spec:
  policyName: cks403-deploy-guard
  validationActions: [Deny]
  matchResources:
    namespaceSelector:
      matchLabels:
        kubernetes.io/metadata.name: cks-403
```
Bẫy: `validationActions` mặc định không có -> phải ghi `Deny` (không phải `deny`, phân biệt hoa thường); `Warn`/`Audit` không chặn; `replicas` có thể null khi không khai báo trong request thật nhưng API server đã default = 1 trước khi vào validating admission; `has()` cần thiết vì `limits` là optional.
</details>
