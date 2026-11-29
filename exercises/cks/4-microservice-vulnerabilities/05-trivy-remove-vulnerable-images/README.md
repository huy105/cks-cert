# Bài 4-05: Trivy — tìm và gỡ Deployment dùng image có lỗ hổng CRITICAL
**Domain:** Minimize Microservice Vulnerabilities | **Độ khó:** Medium | **Thời gian:** 15 phút | **Chạm mục README:** 4.1
**Context/Node:** dùng context hiện tại, namespace `cks-405`; file kết quả ghi trên máy chạy `kubectl`/`trivy`
**Yêu cầu:** `trivy` đã cài trên máy chạy bài và có thể tải vulnerability DB (cần Internet lần đầu). Nếu thiếu, `setup.sh` in hướng dẫn cài và `exit 3`.

## Đề bài
Namespace `cks-405` có 5 Deployment: `web-old`, `cache-old`, `tools`, `web-new`, `legacy-os`, mỗi cái dùng 1 image khác nhau.

1. Dùng Trivy quét image của từng Deployment (chỉ xét lỗ hổng mức **CRITICAL**, **không** dùng `--ignore-unfixed`). Ghi tên các Deployment có image chứa **ít nhất 1** lỗ hổng CRITICAL vào `/tmp/cks-405/critical.txt`, mỗi tên một dòng.
2. **Xoá** các Deployment đó khỏi namespace. Deployment không có CRITICAL phải được giữ nguyên.
3. Lưu báo cáo dạng bảng của image `nginx:1.19`, chỉ gồm severity `HIGH,CRITICAL`, vào `/tmp/cks-405/nginx-1.19.txt`.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 4-05

## Verify
`bash verify.sh`

## Gợi ý
- Lấy image: `kubectl -n cks-405 get deploy -o custom-columns=NAME:.metadata.name,IMAGE:.spec.template.spec.containers[0].image`
- `trivy image --severity CRITICAL <image>`; kết quả đếm ở dòng `Total: N (CRITICAL: N)`.
- https://trivy.dev/latest/docs/target/container_image/

<details><summary>Đáp án</summary>

```bash
mkdir -p /tmp/cks-405
kubectl -n cks-405 get deploy -o custom-columns=N:.metadata.name,I:.spec.template.spec.containers[0].image --no-headers | \
while read n i; do
  c=$(trivy image -q --severity CRITICAL --format json "$i" | grep -c '"Severity": "CRITICAL"')
  echo "$n $i CRITICAL=$c"
  [ "$c" -gt 0 ] && echo "$n" >> /tmp/cks-405/critical.txt
done
xargs -a /tmp/cks-405/critical.txt kubectl -n cks-405 delete deploy
trivy image --severity HIGH,CRITICAL nginx:1.19 > /tmp/cks-405/nginx-1.19.txt
```
Kết quả phụ thuộc DB tại thời điểm quét (thường `nginx:1.19`, `redis:5.0`, `alpine:3.10` có CRITICAL; `busybox:1.36` và `nginx:1.27-alpine` thường không có) nên verify tự quét lại để so khớp. Bẫy: quét nhầm image theo tag khác, quên redirect file, xoá nhầm Deployment sạch; dùng `--exit-code 1` khi muốn script/CI fail nếu có lỗ hổng.
</details>
