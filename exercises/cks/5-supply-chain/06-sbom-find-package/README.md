# Bài 5-06: Tìm container chứa package lỗ hổng, sinh SPDX SBOM, gỡ container
**Domain:** 5 Supply Chain Security | **Độ khó:** Hard | **Thời gian:** 12 phút | **Chạm mục README:** 5.0
**Context/Node:** context hiện tại, namespace `cks-506`, thư mục làm việc `/tmp/cks-506/`.

**Yêu cầu:** có `trivy` (hoặc `syft`) trên máy làm bài; kéo được image `alpine` từ Docker Hub.

## Đề bài
Deployment `data-processor` trong namespace `cks-506` chạy 3 container, mỗi container dùng một image dựa trên Alpine. Security team báo một trong số đó chứa package **`libcrypto3` phiên bản `3.1.4-r5`**.

1. Xác định container/image chứa đúng phiên bản đó.
2. Sinh SBOM định dạng **SPDX JSON** của image đó và lưu vào `/tmp/cks-506/sbom.spdx.json`.
3. **Gỡ container đó** khỏi Deployment `data-processor`. Không thay đổi 2 container còn lại; Deployment phải rollout xong.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 5-06

## Verify
`bash verify.sh`

## Gợi ý
- https://trivy.dev/latest/docs/supply-chain/sbom/ ; https://github.com/anchore/syft ; https://kubernetes-sigs.github.io/bom/
- Trong container Alpine: `apk list -I libcrypto3`.

<details><summary>Đáp án</summary>

```bash
kubectl -n cks-506 get deploy data-processor -o jsonpath='{range .spec.template.spec.containers[*]}{.name}{" "}{.image}{"\n"}{end}'

# cách 1: hỏi trực tiếp trong container
for c in $(kubectl -n cks-506 get deploy data-processor -o jsonpath='{.spec.template.spec.containers[*].name}'); do
  echo "== $c"; kubectl -n cks-506 exec deploy/data-processor -c $c -- apk list -I libcrypto3
done
# cách 2: quét image
trivy image --list-all-pkgs --format json alpine:3.19.1 | jq -r '.Results[].Packages[]? | select(.Name=="libcrypto3") | .Version'
# -> container transformer (alpine:3.19.1)

syft alpine:3.19.1 -o spdx-json=/tmp/cks-506/sbom.spdx.json
#   hoặc: trivy image --format spdx-json --output /tmp/cks-506/sbom.spdx.json alpine:3.19.1
grep -c '3.1.4-r5' /tmp/cks-506/sbom.spdx.json

kubectl -n cks-506 edit deploy data-processor   # xoá nguyên khối container "transformer"
kubectl -n cks-506 rollout status deploy data-processor
```
Bẫy hay gặp: nhầm `spdx` (tag-value) với `spdx-json`; sinh SBOM cho nhầm image; tag image không nói lên version package nên phải kiểm tra thật; xoá nhầm container; `kubectl exec` vào pod cũ đang Terminating.
Trên đề thi có thể được yêu cầu dùng `bom`: `bom generate --image alpine:3.19.1 --format json --output /tmp/cks-506/sbom.spdx.json`.
</details>
