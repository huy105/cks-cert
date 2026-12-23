# Bài 4-07: Gatekeeper — viết Rego từ đầu (cấm privileged, bắt buộc label)
**Domain:** Minimize Microservice Vulnerabilities | **Độ khó:** Hard | **Thời gian:** 20 phút | **Chạm mục README:** 4.3
**Context/Node:** dùng context hiện tại, namespace `cks-407`
**Yêu cầu:** Gatekeeper đã cài (CRD `constrainttemplates.templates.gatekeeper.sh`). Nếu thiếu, `setup.sh` in hướng dẫn cài và `exit 3`.

## Đề bài
Viết 2 policy Gatekeeper từ đầu (lưu manifest ở đâu tuỳ ý, ví dụ `/tmp/cks-407/`).

**Policy 1 — cấm privileged**
- ConstraintTemplate `k8sblockprivileged`, kind `K8sBlockPrivileged`. Vi phạm khi **bất kỳ** container hoặc **initContainer** nào có `securityContext.privileged: true`.
- Constraint tên `cks407-block-privileged`.

**Policy 2 — bắt buộc label**
- ConstraintTemplate `k8srequiredlabels`, kind `K8sRequiredLabels`, parameter `labels` (mảng string). Vi phạm khi object thiếu một label trong danh sách **hoặc label có giá trị rỗng**.
- Constraint tên `cks407-require-team`, yêu cầu label `team`.

Cả 2 Constraint: chỉ áp dụng cho **Pod** trong namespace `cks-407`, `enforcementAction: deny`. Namespace khác (vd `cks-407-other`) không bị ảnh hưởng.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 4-07

## Verify
`bash verify.sh`

## Gợi ý
- Thử nhanh không tạo pod thật: `kubectl -n cks-407 apply --dry-run=server -f pod.yaml`.
- Rego: `input.review.object`, `input.parameters`; tìm phần tử thiếu bằng phép trừ 2 set.
- https://kubernetes.io/blog/2019/08/06/opa-gatekeeper-policy-and-governance-for-kubernetes/

<details><summary>Đáp án</summary>

```yaml
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8sblockprivileged
spec:
  crd:
    spec:
      names: {kind: K8sBlockPrivileged}
  targets:
  - target: admission.k8s.gatekeeper.sh
    rego: |
      package k8sblockprivileged

      violation[{"msg": msg}] {
        c := all_containers[_]
        c.securityContext.privileged
        msg := sprintf("container <%v> không được chạy privileged", [c.name])
      }

      all_containers[c] { c := input.review.object.spec.containers[_] }
      all_containers[c] { c := input.review.object.spec.initContainers[_] }
      all_containers[c] { c := input.review.object.spec.ephemeralContainers[_] }
---
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8srequiredlabels
spec:
  crd:
    spec:
      names: {kind: K8sRequiredLabels}
      validation:
        openAPIV3Schema:
          type: object
          properties:
            labels: {type: array, items: {type: string}}
  targets:
  - target: admission.k8s.gatekeeper.sh
    rego: |
      package k8srequiredlabels

      violation[{"msg": msg}] {
        required := input.parameters.labels[_]
        not has_value(required)
        msg := sprintf("thiếu label bắt buộc <%v>", [required])
      }

      has_value(key) {
        input.review.object.metadata.labels[key] != ""
      }
```
Đợi CRD của constraint được tạo rồi mới apply Constraint:
```yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sBlockPrivileged
metadata:
  name: cks407-block-privileged
spec:
  enforcementAction: deny
  match:
    kinds: [{apiGroups: [""], kinds: ["Pod"]}]
    namespaces: ["cks-407"]
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: cks407-require-team
spec:
  enforcementAction: deny
  match:
    kinds: [{apiGroups: [""], kinds: ["Pod"]}]
    namespaces: ["cks-407"]
  parameters:
    labels: ["team"]
```
Bẫy:
- Chỉ duyệt `containers` thì `initContainers` bypass được.
- Nhiều rule cùng tên `all_containers` / `violation` là phép **OR**; các dòng trong 1 rule là **AND**.
- Schema `openAPIV3Schema` thiếu `labels` thì parameter bị prune/từ chối.
- Template apply xong cần vài giây mới có CRD (lỗi `no matches for kind` thì apply lại).
- Constraint chỉ chặn request mới; pod cũ vi phạm chỉ hiện trong `status.violations` (audit).
</details>
