# Bài 1-03: Chặn truy cập cloud metadata endpoint (169.254.169.254)
**Domain:** Cluster Setup | **Độ khó:** Easy | **Thời gian:** 8 phút | **Chạm mục README:** 1.4
**Context/Node:** dùng context hiện tại, namespace `cks-103`. **Yêu cầu:** CNI hỗ trợ NetworkPolicy.

## Đề bài
Namespace `cks-103` có pod `app` (busybox) và pod `web` (nginx, Service `web` cổng 80). Pod `app` bị SSRF có thể gọi `http://169.254.169.254/` để lấy credentials của node.

Tạo NetworkPolicy tên `deny-metadata` trong `cks-103` sao cho:

1. Áp dụng cho **mọi pod** trong namespace.
2. **Chặn egress** tới `169.254.169.254/32`.
3. Mọi egress khác vẫn **được phép** (pod `app` vẫn gọi được `http://web` — gồm cả DNS).

Không xoá/sửa pod. Chỉ tạo đúng một policy.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 1-03

## Verify
`bash verify.sh`

## Gợi ý
- Dùng `ipBlock` với `cidr` + `except`.
- https://kubernetes.io/docs/concepts/services-networking/network-policies/#networkpolicy-resource
- Test: `kubectl -n cks-103 exec app -- wget -T2 -qO- http://web`

<details><summary>Đáp án</summary>

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: deny-metadata, namespace: cks-103}
spec:
  podSelector: {}
  policyTypes: [Egress]
  egress:
    - to:
        - ipBlock:
            cidr: 0.0.0.0/0
            except: [169.254.169.254/32]
```
Bẫy: thiếu `policyTypes: [Egress]`; viết `egress: []`/bỏ `to` thì chặn hết (cả DNS); chỉ liệt kê `169.254.169.254/32` làm `cidr` sẽ là *allow chỉ IP đó* (ngược yêu cầu). Trên môi trường không phải cloud, kết nối tới metadata vốn đã fail nên verify chủ yếu kiểm tra cấu trúc policy + egress hợp lệ vẫn thông.
Mở rộng thực tế: kubelet read-only port 10255 phải tắt (xem bài 1-05).
</details>
