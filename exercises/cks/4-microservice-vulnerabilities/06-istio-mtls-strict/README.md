# Bài 4-06: Istio — bắt buộc mTLS STRICT cho namespace
**Domain:** Minimize Microservice Vulnerabilities | **Độ khó:** Medium | **Thời gian:** 12 phút | **Chạm mục README:** 4.4
**Context/Node:** dùng context hiện tại, namespace `cks-406` (và `cks-406-out` làm client ngoài mesh)
**Yêu cầu:** Istio đã cài (CRD `peerauthentications.security.istio.io` + sidecar injector). Nếu thiếu, `setup.sh` in hướng dẫn cài và `exit 3`.

## Đề bài
Namespace `cks-406` có Deployment `web` (Service `web`, port 80) và Deployment `client`. Cả hai đang chạy **không có sidecar**, traffic là plaintext. Namespace đang có sẵn PeerAuthentication `default` ở chế độ `PERMISSIVE`.

1. Bật automatic sidecar injection cho namespace `cks-406` và làm cho các pod hiện có nhận sidecar `istio-proxy`.
2. Cấu hình PeerAuthentication `default` trong `cks-406` để **mọi** workload trong namespace chỉ nhận traffic **mTLS** (`STRICT`). Không áp dụng cho toàn mesh, không để ngoại lệ theo workload hay port.
3. Kết quả: `client` (trong mesh) gọi được `http://web.cks-406`; pod trong `cks-406-out` (không sidecar) **không** gọi được.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 4-06

## Verify
`bash verify.sh`

## Gợi ý
- Injection dựa trên label namespace; pod đang chạy không tự được inject.
- https://istio.io/latest/docs/setup/additional-setup/sidecar-injection/
- https://istio.io/latest/docs/reference/config/security/peer_authentication/

<details><summary>Đáp án</summary>

```bash
kubectl label ns cks-406 istio-injection=enabled --overwrite
kubectl -n cks-406 rollout restart deploy web client
kubectl -n cks-406 rollout status deploy web
kubectl -n cks-406 rollout status deploy client
```
```yaml
apiVersion: security.istio.io/v1   # Istio cũ: v1beta1
kind: PeerAuthentication
metadata:
  name: default
  namespace: cks-406
spec:
  mtls:
    mode: STRICT
```
Kiểm tra:
```bash
kubectl -n cks-406 exec deploy/client -c client -- curl -s -m 5 http://web.cks-406          # OK
kubectl -n cks-406-out exec deploy/client -- curl -s -m 5 http://web.cks-406                # bị reset
```
Bẫy:
- Quên `rollout restart` thì pod vẫn không có sidecar.
- Đặt policy tên `default` trong `istio-system` là STRICT cho **toàn mesh**, không đúng đề.
- Policy có `selector` chỉ áp cho workload được chọn; `portLevelMtls` tạo ngoại lệ theo port.
- Từ Istio 1.27+ / khi bật native sidecar, `istio-proxy` nằm trong `initContainers` (restartPolicy: Always), không nằm trong `containers`.
</details>
