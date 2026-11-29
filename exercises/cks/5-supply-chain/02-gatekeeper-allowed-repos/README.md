# Bài 5-02: Gatekeeper K8sAllowedRepos giới hạn registry
**Domain:** 5 Supply Chain Security | **Độ khó:** Medium | **Thời gian:** 12 phút | **Chạm mục README:** 5.0
**Context/Node:** dùng context hiện tại, namespace `cks-502`.

**Yêu cầu:** Gatekeeper đã cài, và `ConstraintTemplate` `k8sallowedrepos` đã có (từ Gatekeeper Library).

## Đề bài
Namespace `cks-502` chỉ được phép chạy image từ các registry tin cậy.
1. Tạo constraint kiểu `K8sAllowedRepos` tên **`ns-allowed-repos`**, áp dụng cho `Pod` **chỉ trong namespace `cks-502`**, chỉ cho phép image bắt đầu bằng:
   - `registry.k8s.io/`
   - `ghcr.io/myorg/`
2. Pod `legacy` trong `cks-502` đang dùng image `busybox:1.36` (vi phạm policy). Thay bằng image `registry.k8s.io/pause:3.9` và đảm bảo pod `legacy` Running.
3. Policy phải chặn cả `initContainers` và không ảnh hưởng namespace khác.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 5-02

## Verify
`bash verify.sh`

## Gợi ý
- https://open-policy-agent.github.io/gatekeeper-library/website/validation/allowedrepos/
- `kubectl get constrainttemplate`, `kubectl explain k8sallowedrepos.spec` (sau khi CRD có).
- Pod không sửa được image `legacy` kiểu khác ngoài image? (image có thể sửa in-place bằng `kubectl set image`/`edit`; nếu bị từ chối thì xoá và tạo lại.)

<details><summary>Đáp án</summary>

```yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sAllowedRepos
metadata:
  name: ns-allowed-repos
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaces: ["cks-502"]
  parameters:
    repos:
      - "registry.k8s.io/"
      - "ghcr.io/myorg/"
```
```bash
kubectl delete pod legacy -n cks-502 --force --grace-period=0
kubectl run legacy -n cks-502 --image=registry.k8s.io/pause:3.9
```
Bẫy: repos so khớp theo **prefix chuỗi** của image nên phải có dấu `/` cuối (nếu không `ghcr.io/myorg-evil/x` cũng khớp); image ngắn như `nginx` hay `busybox:1.36` KHÔNG bắt đầu bằng `docker.io/` nên cũng bị chặn; thiếu `match.namespaces` sẽ chặn cả cluster.
</details>
