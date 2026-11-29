# Bài 4-02: OPA Gatekeeper — chỉ cho phép image từ registry được duyệt
**Domain:** Minimize Microservice Vulnerabilities | **Độ khó:** Hard | **Thời gian:** 18 phút | **Chạm mục README:** 4.3
**Context/Node:** dùng context hiện tại, namespace `cks-402`
**Yêu cầu:** Gatekeeper đã cài (CRD `constrainttemplates.templates.gatekeeper.sh`). Nếu thiếu, `setup.sh` in hướng dẫn cài và `exit 3`.

## Đề bài
Viết policy Gatekeeper từ đầu (lưu manifest ở đâu tuỳ ý, ví dụ `/tmp/cks-402/`):

1. Tạo **ConstraintTemplate** tên `k8sallowedrepos`, sinh ra Constraint kind **`K8sAllowedRepos`**, có parameter `repos` (mảng string). Rego phải báo vi phạm khi **bất kỳ** container hoặc **initContainer** nào có `image` không bắt đầu bằng (prefix) một giá trị nào trong `repos`.
2. Tạo **Constraint** kind `K8sAllowedRepos` tên `cks402-allowed-repos`:
   - chỉ áp dụng cho **Pod** trong namespace `cks-402` (namespace khác, vd `cks-402-other`, không bị ảnh hưởng);
   - `repos`: `registry.k8s.io/` và `ghcr.io/myorg/`;
   - `enforcementAction: deny`.
3. Message vi phạm nêu rõ tên container và image.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 4-02

## Verify
`bash verify.sh`

## Gợi ý
- Constraint kind lấy từ `spec.crd.spec.names.kind` của template; sau khi apply template phải đợi CRD của constraint được tạo (`kubectl get crd | grep gatekeeper`).
- Rego: duyệt `input.review.object.spec.containers[_]` và `initContainers[_]`; dùng `startswith`.
- Mẫu: https://kubernetes.io/blog/2019/08/06/opa-gatekeeper-policy-and-governance-for-kubernetes/

<details><summary>Đáp án</summary>

```yaml
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8sallowedrepos
spec:
  crd:
    spec:
      names: {kind: K8sAllowedRepos}
      validation:
        openAPIV3Schema:
          type: object
          properties:
            repos: {type: array, items: {type: string}}
  targets:
  - target: admission.k8s.gatekeeper.sh
    rego: |
      package k8sallowedrepos

      violation[{"msg": msg}] {
        c := input.review.object.spec.containers[_]
        not allowed(c.image)
        msg := sprintf("container <%v> dùng image <%v> không thuộc registry cho phép %v", [c.name, c.image, input.parameters.repos])
      }

      violation[{"msg": msg}] {
        c := input.review.object.spec.initContainers[_]
        not allowed(c.image)
        msg := sprintf("initContainer <%v> dùng image <%v> không thuộc registry cho phép %v", [c.name, c.image, input.parameters.repos])
      }

      allowed(img) {
        repo := input.parameters.repos[_]
        startswith(img, repo)
      }
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sAllowedRepos
metadata:
  name: cks402-allowed-repos
spec:
  enforcementAction: deny
  match:
    kinds: [{apiGroups: [""], kinds: ["Pod"]}]
    namespaces: ["cks-402"]
  parameters:
    repos: ["registry.k8s.io/", "ghcr.io/myorg/"]
```
Bẫy: tên `package` nên khớp tên template (viết thường); quên `initContainers` thì bypass được; `match.namespaces` thiếu thì policy chặn cả cluster; apply Constraint ngay sau Template có thể lỗi "no matches for kind" -> đợi vài giây rồi apply lại; `input.parameters` (không phải `input.review.parameters`).
</details>
