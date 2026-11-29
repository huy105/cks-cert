# Bài 5-05: Ký và verify artifact bằng cosign (key cục bộ)
**Domain:** 5 Supply Chain Security | **Độ khó:** Medium | **Thời gian:** 12 phút | **Chạm mục README:** 5.1
**Context/Node:** context hiện tại, namespace `cks-505`, thư mục làm việc `/tmp/cks-505/`.

**Yêu cầu:** đã cài `cosign` (setup kiểm tra). Không cần registry: dùng `sign-blob`/`verify-blob`.

## Đề bài
Trong `/tmp/cks-505/` có 2 manifest: `release.yaml` (bản phát hành chính thức của team) và `release-mirror.yaml` (bản lấy từ mirror không tin cậy, nội dung khác).
1. Sinh cặp khoá cosign **ngay trong `/tmp/cks-505/`** (`cosign.key`, `cosign.pub`), mật khẩu rỗng.
2. Ký `release.yaml` bằng `cosign.key`, lưu chữ ký ở `/tmp/cks-505/release.yaml.sig` (không upload transparency log).
3. Verify cả `release.yaml` và `release-mirror.yaml` bằng `cosign.pub` với chữ ký trên. Ghi tên file **verify thành công** (mỗi dòng 1 tên) vào `/tmp/cks-505/verified.txt`.
4. Chỉ `kubectl apply` file đã verify thành công. Deployment `release-app` phải chạy trong `cks-505`.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 5-05

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/tasks/administer-cluster/verify-signed-artifacts/
- `cosign sign-blob --help`, `cosign verify-blob --help`; biến môi trường `COSIGN_PASSWORD=""`.
- Verify keyed offline cần `--insecure-ignore-tlog=true` (cosign v2.x; v3 có thể thêm `--use-signing-config=false` khi ký).

<details><summary>Đáp án</summary>

```bash
cd /tmp/cks-505
export COSIGN_PASSWORD=""
cosign generate-key-pair
cosign sign-blob --yes --key cosign.key --tlog-upload=false --output-signature release.yaml.sig release.yaml
cosign verify-blob --key cosign.pub --signature release.yaml.sig --insecure-ignore-tlog=true release.yaml        # Verified OK
cosign verify-blob --key cosign.pub --signature release.yaml.sig --insecure-ignore-tlog=true release-mirror.yaml # lỗi invalid signature
echo release.yaml > verified.txt
kubectl apply -f release.yaml
```
Bẫy: chữ ký gắn với nội dung (hash) file nên đổi 1 byte là verify fail; khoá private `cosign.key` không bao giờ phát tán, chỉ phân phối `cosign.pub`; không verify mà apply thẳng là bỏ qua mục đích ký.
</details>
