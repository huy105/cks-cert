# Bài 4-09: ServiceAccount token ngắn hạn + TLS Secret mount an toàn
**Domain:** Minimize Microservice Vulnerabilities | **Độ khó:** Medium | **Thời gian:** 12 phút | **Chạm mục README:** 4.5
**Context/Node:** dùng context hiện tại, namespace `cks-409`; file cert nằm trên máy chạy `kubectl`

## Đề bài
Deployment `api` trong namespace `cks-409` chạy với ServiceAccount `api-sa` và đang được tự động mount token mặc định (token cho kube-apiserver), trong khi app chỉ cần gọi Vault.

1. Tắt tự động mount token trên ServiceAccount `api-sa`, và đảm bảo pod của `api` **không còn** `/var/run/secrets/kubernetes.io/serviceaccount/token`.
2. Cấp cho pod một token **projected** tại đúng đường dẫn `/var/run/secrets/tokens/api-token`, audience `vault`, hết hạn sau **600 giây**, mount read-only.
3. Tạo Secret kiểu `kubernetes.io/tls` tên `api-tls` từ `/tmp/cks-409/tls.crt` và `/tmp/cks-409/tls.key`.
4. Mount Secret `api-tls` vào `/etc/tls`, **readOnly**, `defaultMode: 0400`.

Deployment vẫn tên `api`, image không đổi, 1/1 available, dùng ServiceAccount `api-sa`.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 4-09   (cần `openssl` để sinh cert)

## Verify
`bash verify.sh`

## Gợi ý
- Đọc kỹ pod template hiện tại: field ở pod spec **ghi đè** field ở ServiceAccount.
- `kubectl create secret tls -h`
- https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/ , https://kubernetes.io/docs/concepts/storage/projected-volumes/

<details><summary>Đáp án</summary>

```bash
kubectl -n cks-409 patch sa api-sa -p '{"automountServiceAccountToken": false}'
kubectl -n cks-409 create secret tls api-tls --cert=/tmp/cks-409/tls.crt --key=/tmp/cks-409/tls.key
kubectl -n cks-409 edit deploy api
```
```yaml
    spec:
      serviceAccountName: api-sa
      automountServiceAccountToken: false     # đang là true -> ghi đè SA
      containers:
      - name: api
        image: busybox:1.36
        command: ["sleep", "36000"]
        volumeMounts:
        - {name: token, mountPath: /var/run/secrets/tokens, readOnly: true}
        - {name: tls, mountPath: /etc/tls, readOnly: true}
      volumes:
      - name: token
        projected:
          sources:
          - serviceAccountToken:
              path: api-token
              audience: vault
              expirationSeconds: 600
      - name: tls
        secret:
          secretName: api-tls
          defaultMode: 0400
```
Bẫy: chỉ sửa SA mà pod spec vẫn `automountServiceAccountToken: true` thì token vẫn bị mount; `expirationSeconds` tối thiểu 600; `defaultMode: 400` (thập phân) là sai quyền; `path` là tên file bên trong `mountPath`.
</details>
