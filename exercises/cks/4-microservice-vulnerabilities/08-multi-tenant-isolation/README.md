# Bài 4-08: Cô lập multi-tenant — ResourceQuota, LimitRange, NetworkPolicy
**Domain:** Minimize Microservice Vulnerabilities | **Độ khó:** Medium | **Thời gian:** 15 phút | **Chạm mục README:** 4 (multi-tenancy)
**Context/Node:** dùng context hiện tại, namespace `cks-408-a`, `cks-408-b` (CNI phải hỗ trợ NetworkPolicy, vd Calico)

## Đề bài
Hai tenant dùng chung cluster: `cks-408-a` và `cks-408-b`, mỗi namespace có Deployment/Service `web` (port 80) và pod `client`. Namespace `cks-408-shared` chứa một service nội bộ `web` mà tenant không được phép gọi. Hiện tại mọi thứ gọi được nhau.

1. Trong `cks-408-a`, tạo ResourceQuota `tenant-quota`: `requests.cpu: 500m`, `requests.memory: 512Mi`, `limits.cpu: "1"`, `limits.memory: 1Gi`, `pods: "5"`.
2. Trong `cks-408-a`, tạo LimitRange `tenant-limits` cho container: default request `cpu 50m / memory 64Mi`, default limit `cpu 200m / memory 128Mi`, max `cpu 500m / memory 256Mi`.
3. Deployment `web` trong `cks-408-a` đang chạy 2 replicas không khai báo resources. Làm cho các pod của nó có requests/limits theo mặc định ở trên mà **không** sửa `resources` trong Deployment.
4. Trong **cả** `cks-408-a` và `cks-408-b`, tạo NetworkPolicy `tenant-isolation` áp cho mọi pod:
   - Ingress: chỉ từ pod trong **cùng namespace**.
   - Egress: chỉ tới pod trong **cùng namespace**, và DNS (UDP/TCP 53) tới namespace `kube-system`.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 4-08

## Verify
`bash verify.sh`

## Gợi ý
- LimitRange chỉ tác động lúc pod được **tạo**.
- `podSelector: {}` trong `from`/`to` nghĩa là mọi pod cùng namespace.
- https://kubernetes.io/docs/concepts/policy/resource-quotas/ , https://kubernetes.io/docs/concepts/policy/limit-range/ , https://kubernetes.io/docs/concepts/services-networking/network-policies/

<details><summary>Đáp án</summary>

```yaml
apiVersion: v1
kind: ResourceQuota
metadata: {name: tenant-quota, namespace: cks-408-a}
spec:
  hard:
    requests.cpu: 500m
    requests.memory: 512Mi
    limits.cpu: "1"
    limits.memory: 1Gi
    pods: "5"
---
apiVersion: v1
kind: LimitRange
metadata: {name: tenant-limits, namespace: cks-408-a}
spec:
  limits:
  - type: Container
    defaultRequest: {cpu: 50m, memory: 64Mi}
    default: {cpu: 200m, memory: 128Mi}
    max: {cpu: 500m, memory: 256Mi}
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: tenant-isolation, namespace: cks-408-a}   # lặp lại cho cks-408-b
spec:
  podSelector: {}
  policyTypes: [Ingress, Egress]
  ingress:
  - from:
    - podSelector: {}
  egress:
  - to:
    - podSelector: {}
  - to:
    - namespaceSelector:
        matchLabels: {kubernetes.io/metadata.name: kube-system}
    ports:
    - {protocol: UDP, port: 53}
    - {protocol: TCP, port: 53}
```
```bash
kubectl -n cks-408-a rollout restart deploy web
```
Bẫy:
- Quên rule DNS thì gọi theo tên service bị fail dù cùng namespace.
- `namespaceSelector: {}` = **mọi** namespace, khác hẳn `podSelector: {}`.
- Khi namespace có quota cho requests/limits, pod không khai báo resources bị từ chối nếu không có LimitRange cấp default.
</details>
