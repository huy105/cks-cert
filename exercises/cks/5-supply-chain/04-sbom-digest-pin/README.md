# Bài 5-04: Sinh SBOM và pin image bằng digest
**Domain:** 5 Supply Chain Security | **Độ khó:** Easy | **Thời gian:** 10 phút | **Chạm mục README:** 5.0, 5.4
**Context/Node:** context hiện tại, namespace `cks-504`, thư mục làm việc `/tmp/cks-504/`.

**Yêu cầu:** cài `syft` **hoặc** `trivy` (setup kiểm tra). Node/cluster kéo được image `nginx:1.25-alpine`.

## Đề bài
1. Sinh SBOM định dạng **CycloneDX JSON** cho image `nginx:1.25-alpine` và lưu tại `/tmp/cks-504/sbom.cdx.json`.
2. Từ SBOM, tìm **version của package `musl`** và ghi đúng chuỗi version (vd `1.2.4_git20230717-r4`) vào file `/tmp/cks-504/musl-version.txt` (1 dòng).
3. Deployment `legacy` trong `cks-504` đang dùng `busybox:latest` (tag trôi nổi). Sửa để dùng **`nginx` image pin theo digest** của `nginx:1.25-alpine` (dạng `nginx@sha256:...` hoặc `docker.io/library/nginx@sha256:...`), không dùng tag. Deployment phải rollout xong (1/1 Ready).

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 5-04

## Verify
`bash verify.sh`

## Gợi ý
- https://trivy.dev/latest/docs/supply-chain/sbom/ ; https://github.com/anchore/syft
- Digest lấy từ `imageID` của pod đang chạy image đó, hoặc `crictl inspecti`.
- https://kubernetes.io/docs/concepts/containers/images/

<details><summary>Đáp án</summary>

```bash
syft nginx:1.25-alpine -o cyclonedx-json=/tmp/cks-504/sbom.cdx.json
#   hoặc: trivy image --format cyclonedx --output /tmp/cks-504/sbom.cdx.json nginx:1.25-alpine
jq -r '.components[]|select(.name=="musl")|.version' /tmp/cks-504/sbom.cdx.json | head -1 > /tmp/cks-504/musl-version.txt

kubectl run tmp-d -n cks-504 --image=nginx:1.25-alpine --restart=Never
kubectl get pod tmp-d -n cks-504 -o jsonpath='{.status.containerStatuses[0].imageID}'   # lấy phần @sha256:...
kubectl set image deploy/legacy -n cks-504 '*=nginx@sha256:<digest>'
kubectl delete pod tmp-d -n cks-504
```
Bẫy: chọn digest của đúng tag cần pin (digest của manifest list/index khớp với imageID); đổi image của container tên `app` phải đúng tên container (dùng `'*='` để đổi tất cả); tag chỉ là con trỏ có thể bị đổi, digest thì bất biến.
</details>
