# Bài 1-04: Ingress TLS với Secret kubernetes.io/tls
**Domain:** Cluster Setup | **Độ khó:** Medium | **Thời gian:** 10 phút | **Chạm mục README:** 1.3
**Context/Node:** dùng context hiện tại, namespace `cks-104`. **Yêu cầu:** `openssl` trên máy chạy setup (không cần Ingress controller thật).

## Đề bài
Namespace `cks-104` có Deployment `web` và Service `web` (ClusterIP, cổng 80). Cert/key tự ký cho host `shop.cks.local` nằm ở `/tmp/cks-104/tls.crt` và `/tmp/cks-104/tls.key`.

Trong namespace đã có sẵn một Secret tên `web-tls` do đồng nghiệp tạo sai (kiểu `Opaque`).

1. Làm cho Secret `web-tls` trong `cks-104` là kiểu `kubernetes.io/tls`, chứa đúng cert/key ở trên.
2. Tạo Ingress `web` trong `cks-104`:
   - `ingressClassName: nginx`
   - rule host `shop.cks.local`, path `/` (Prefix) -> Service `web` cổng 80
   - TLS cho host `shop.cks.local` dùng Secret `web-tls`
3. Service `web` phải giữ nguyên `ClusterIP` (không mở NodePort/LoadBalancer).

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 1-04

## Verify
`bash verify.sh`

## Gợi ý
- Secret đã tạo không đổi `type` được — phải xoá rồi tạo lại.
- `kubectl create secret tls -h`, `kubectl create ingress -h`
- https://kubernetes.io/docs/concepts/services-networking/ingress/#tls

<details><summary>Đáp án</summary>

```bash
kubectl -n cks-104 delete secret web-tls
kubectl -n cks-104 create secret tls web-tls --cert=/tmp/cks-104/tls.crt --key=/tmp/cks-104/tls.key
kubectl -n cks-104 create ingress web --class=nginx \
  --rule="shop.cks.local/*=web:80,tls=web-tls"
```
Hoặc YAML:
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata: {name: web, namespace: cks-104}
spec:
  ingressClassName: nginx
  tls:
    - hosts: [shop.cks.local]
      secretName: web-tls
  rules:
    - host: shop.cks.local
      http:
        paths:
          - {path: /, pathType: Prefix, backend: {service: {name: web, port: {number: 80}}}}
```
Bẫy: `kubectl create secret generic` cho ra Opaque (Ingress controller không dùng được); Secret phải cùng namespace với Ingress; `hosts` trong `tls` phải khớp host của rule. Phần `tls=` của `--rule` là hợp lệ từ kubectl 1.14+.
</details>
