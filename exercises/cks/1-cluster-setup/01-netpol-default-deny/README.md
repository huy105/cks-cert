# Bài 1-01: NetworkPolicy default-deny + allow có chọn lọc (kèm DNS)
**Domain:** Cluster Setup | **Độ khó:** Easy | **Thời gian:** 8 phút | **Chạm mục README:** 1.1
**Context/Node:** dùng context hiện tại, namespace `cks-101`. **Yêu cầu:** CNI hỗ trợ NetworkPolicy (Calico/Cilium...; Flannel thì không enforce được).

## Đề bài
Namespace `cks-101` có 3 pod: `frontend` (label `app=frontend`), `backend` (label `app=backend`, nginx cổng 80, Service `backend`) và `other` (label `app=other`).

Hiện tại mọi pod nói chuyện được với nhau. Hãy tạo NetworkPolicy trong `cks-101` để đạt đúng yêu cầu:

1. Mặc định **chặn toàn bộ ingress và egress** của mọi pod trong namespace (policy tên `default-deny-all`).
2. Chỉ cho phép pod `app=frontend` kết nối tới pod `app=backend` trên **TCP 80** (policy tên `allow-frontend-backend`; nhớ mở cả chiều ingress của backend lẫn egress của frontend).
3. Pod `frontend` vẫn phải **resolve được DNS** (Service `backend` gọi bằng tên) — mở UDP/TCP 53.
4. Pod `other` không được vào được `backend`, và `frontend` không được gọi sang `other`.

Không sửa/xoá pod, service.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 1-01

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/concepts/services-networking/network-policies/ (mẫu default deny all).
- Đã có `policyTypes: [Egress]` thì egress rule mới có tác dụng; egress bị chặn thì DNS cũng bị chặn.
- Test: `kubectl exec -n cks-101 frontend -- wget -T3 -qO- http://backend`

<details><summary>Đáp án</summary>

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: default-deny-all, namespace: cks-101}
spec:
  podSelector: {}
  policyTypes: [Ingress, Egress]
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: allow-frontend-backend, namespace: cks-101}
spec:
  podSelector:
    matchLabels: {app: backend}
  policyTypes: [Ingress]
  ingress:
    - from:
        - podSelector: {matchLabels: {app: frontend}}
      ports: [{protocol: TCP, port: 80}]
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: allow-frontend-egress, namespace: cks-101}
spec:
  podSelector:
    matchLabels: {app: frontend}
  policyTypes: [Egress]
  egress:
    - to:
        - podSelector: {matchLabels: {app: backend}}
      ports: [{protocol: TCP, port: 80}]
    - to:
        - namespaceSelector: {}
      ports:
        - {protocol: UDP, port: 53}
        - {protocol: TCP, port: 53}
```
Bẫy: quên egress cho frontend (chỉ mở ingress backend) -> frontend vẫn bị chặn; quên DNS -> `wget backend` lỗi resolve dù IP vẫn thông. Policy cộng dồn (union) nên chia nhiều policy được.
</details>
