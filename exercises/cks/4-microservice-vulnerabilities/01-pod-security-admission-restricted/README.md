# Bài 4-01: Pod Security Admission restricted + sửa workload vi phạm
**Domain:** Minimize Microservice Vulnerabilities | **Độ khó:** Medium | **Thời gian:** 12 phút | **Chạm mục README:** 4.2
**Context/Node:** dùng context hiện tại, namespace `cks-401` (không cần SSH vào node)

## Đề bài
Namespace `cks-401` đang chạy 3 Deployment: `web`, `worker`, `cache` (mỗi cái 2 replicas, image `busybox:1.36`). Team security yêu cầu namespace này phải tuân thủ Pod Security Standard mức **restricted**.

1. Gắn label lên namespace `cks-401` để **enforce** mức `restricted`, version `latest`. Đồng thời bật thêm `warn` và `audit` cùng mức `restricted`.
2. Sau khi enforce, các Deployment hiện tại sẽ **không rollout được** bản mới (pod mới bị từ chối). Hãy sửa **cả 3 Deployment** (không xoá, không đổi image, giữ `replicas: 2`) để pod tạo ra tuân thủ `restricted` và rollout hoàn tất (2/2 available).
3. Không được hạ mức xuống `baseline`, không được exempt namespace.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 4-01

## Verify
`bash verify.sh`

## Gợi ý
- `kubectl -n cks-401 get rs` / `describe rs` để đọc lý do pod bị từ chối (`violates PodSecurity "restricted:latest"`).
- Bảng yêu cầu của mức restricted: https://kubernetes.io/docs/concepts/security/pod-security-standards/
- Label: https://kubernetes.io/docs/tasks/configure-pod-container/enforce-standards-namespace-labels/

<details><summary>Đáp án</summary>

```bash
kubectl label ns cks-401 \
  pod-security.kubernetes.io/enforce=restricted \
  pod-security.kubernetes.io/enforce-version=latest \
  pod-security.kubernetes.io/warn=restricted \
  pod-security.kubernetes.io/audit=restricted --overwrite
```

Mỗi Deployment cần (pod-level + container-level):
```yaml
spec:
  template:
    spec:
      # hostNetwork: true   -> xoá (deployment cache)
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        seccompProfile: {type: RuntimeDefault}
      containers:
      - name: app
        image: busybox:1.36
        securityContext:
          # privileged: true -> xoá (deployment web)
          allowPrivilegeEscalation: false
          capabilities:
            drop: ["ALL"]       # deployment worker đang add SYS_TIME -> xoá add
```
Có thể dùng `kubectl edit deploy ...` hoặc `kubectl patch`. Bẫy: label đặt xong pod **đang chạy không bị đuổi**, chỉ pod mới bị chặn nên phải kiểm tra rollout; `runAsNonRoot` cần kèm `runAsUser` số (busybox mặc định root); restricted chỉ cho phép add `NET_BIND_SERVICE`; thiếu `seccompProfile` cũng bị chặn.
</details>
