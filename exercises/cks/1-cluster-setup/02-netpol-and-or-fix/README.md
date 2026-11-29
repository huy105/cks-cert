# Bài 1-02: Sửa NetworkPolicy sai (bẫy AND/OR của selector)
**Domain:** Cluster Setup | **Độ khó:** Medium | **Thời gian:** 10 phút | **Chạm mục README:** 1.1
**Context/Node:** dùng context hiện tại, namespace `cks-102` (kèm `cks-102-prod`, `cks-102-dev`). **Yêu cầu:** CNI hỗ trợ NetworkPolicy.

## Đề bài
Pod `api` (label `app=api`, nginx cổng 80) trong namespace `cks-102` đang được bảo vệ bởi NetworkPolicy `allow-web`. Yêu cầu của team:

> Chỉ pod có label `app=web` **và** nằm trong namespace có label `env=prod` mới được gọi `api` trên TCP 80.

Nhưng policy hiện tại cho lọt cả những client không đáng có. Hãy **sửa** policy `allow-web` (được sửa tại chỗ hoặc xoá tạo lại cùng tên) sao cho:

- `web` ở `cks-102-prod` (ns có `env=prod`): **được** vào `api`.
- `batch` ở `cks-102-prod`: **bị chặn**.
- `web` ở `cks-102` (cùng namespace với api): **bị chặn**.
- `web` ở `cks-102-dev` (ns `env=dev`): **bị chặn**.
- Chỉ mở cổng TCP 80, chỉ chiều Ingress. Không đụng tới pod, label, namespace.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 1-02

## Verify
`bash verify.sh`

## Gợi ý
- `kubectl -n cks-102 get netpol allow-web -o yaml` rồi nhìn kỹ dấu `-` trong `from`.
- https://kubernetes.io/docs/concepts/services-networking/network-policies/#behavior-of-to-and-from-selectors
- Namespace kia chỉ được nhận diện qua label: `kubectl get ns --show-labels`.

<details><summary>Đáp án</summary>

Policy hỏng có 2 item riêng trong `from` (= OR): mọi pod trong ns `env=prod` **hoặc** pod `app=web` cùng ns đều vào được. Sửa thành 1 item chứa cả 2 selector (= AND):

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: allow-web, namespace: cks-102}
spec:
  podSelector:
    matchLabels: {app: api}
  policyTypes: [Ingress]
  ingress:
    - from:
        - namespaceSelector: {matchLabels: {env: prod}}
          podSelector: {matchLabels: {app: web}}     # cùng 1 gạch đầu dòng = AND
      ports: [{protocol: TCP, port: 80}]
```
Bẫy: thụt dòng `podSelector` thành item riêng (`- podSelector`) là OR. Sau khi sửa luôn test cả 4 client.
</details>
