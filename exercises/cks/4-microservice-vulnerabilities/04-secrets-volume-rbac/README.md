# Bài 4-04: Secrets — env sang volume, giải mã secret, siết RBAC
**Domain:** Minimize Microservice Vulnerabilities | **Độ khó:** Easy | **Thời gian:** 12 phút | **Chạm mục README:** 4.5
**Context/Node:** dùng context hiện tại, namespace `cks-404`; file kết quả ghi trên máy chạy `kubectl`

## Đề bài
Namespace `cks-404` có Secret `db-cred` (key `user`, `pass`), Secret `legacy-token` (key `token`), Deployment `app` đang nhận mật khẩu qua **biến môi trường**, và ServiceAccount `reader` có quá nhiều quyền.

1. Sửa Deployment `app`: bỏ hoàn toàn env lấy từ secret; mount Secret `db-cred` dạng **volume** vào `/etc/db`, **readOnly: true**, `defaultMode: 0400`. Pod phải chạy lại thành công (1/1).
2. Giải mã giá trị key `token` của Secret `legacy-token` và ghi vào file `/tmp/cks-404/token.txt` (chỉ nội dung đã giải mã, không base64).
3. ServiceAccount `reader` hiện đọc/list được mọi secret trong namespace (Role `reader-role`, RoleBinding `reader-rb`). Siết lại để `reader` chỉ có thể `get` đúng Secret `db-cred`: **không** `list`/`watch` secret, **không** đọc được `legacy-token`.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 4-04

## Verify
`bash verify.sh`

## Gợi ý
- `kubectl get secret legacy-token -o jsonpath='{.data.token}' | base64 -d`
- RBAC giới hạn theo tên secret dùng `resourceNames` (lưu ý: `list`/`watch` không giới hạn được theo tên một cách hữu ích, nên bỏ hẳn).
- https://kubernetes.io/docs/concepts/configuration/secret/ và https://kubernetes.io/docs/concepts/security/secrets-good-practices/

<details><summary>Đáp án</summary>

```bash
mkdir -p /tmp/cks-404
kubectl -n cks-404 get secret legacy-token -o jsonpath='{.data.token}' | base64 -d > /tmp/cks-404/token.txt
```
Deployment `app` (`kubectl -n cks-404 edit deploy app`):
```yaml
      containers:
      - name: app
        # xoá toàn bộ env: secretKeyRef
        volumeMounts:
        - {name: db, mountPath: /etc/db, readOnly: true}
      volumes:
      - name: db
        secret:
          secretName: db-cred
          defaultMode: 0400     # YAML: 0400 (octal); JSON: 256
```
RBAC:
```bash
kubectl -n cks-404 delete role reader-role
kubectl -n cks-404 create role reader-role --verb=get --resource=secrets --resource-name=db-cred
# RoleBinding reader-rb vẫn trỏ tới reader-role nên giữ nguyên
```
Bẫy: `defaultMode` phải ghi dạng octal (`0400`) trong YAML, `400` thập phân = 0620; thêm `resourceNames` cho `list` sẽ không có tác dụng như mong muốn; `kubectl describe pod` lộ env còn volume thì không.
</details>
