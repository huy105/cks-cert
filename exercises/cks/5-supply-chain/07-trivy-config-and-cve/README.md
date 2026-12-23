# Bài 5-07: Trivy — sửa misconfiguration và truy tìm image dính CVE
**Domain:** 5 Supply Chain Security | **Độ khó:** Medium | **Thời gian:** 15 phút | **Chạm mục README:** 5.0, 5.2
**Context/Node:** context hiện tại, namespace `cks-507`, thư mục làm việc `/tmp/cks-507/`.

**Yêu cầu:** đã cài `trivy` (cần mạng để tải vulnerability DB và checks bundle).

## Đề bài
**Phần A — misconfiguration.** Thư mục `/tmp/cks-507/manifests/` chứa manifest của Deployment `report` và `agent` (đang chạy trong `cks-507`).
1. Dùng `trivy config` tìm các lỗi mức **HIGH** và **CRITICAL**.
2. Sửa trực tiếp các file trong thư mục đó cho tới khi không còn lỗi HIGH/CRITICAL, rồi apply lại. Cả 2 Deployment phải Ready, giữ nguyên tên và image. Không được dùng `.trivyignore` hay comment `trivy:ignore`.

**Phần B — CVE.** Kiểm tra **tất cả image** đang được dùng trong namespace `cks-507`, ghi các image dính **`CVE-2023-5363`** vào `/tmp/cks-507/vulnerable-images.txt`, mỗi dòng một image, đúng chuỗi như khai báo trong Pod spec. Không cần xoá hay sửa các workload đó.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 5-07

## Verify
`bash verify.sh`

## Gợi ý
- https://trivy.dev/latest/docs/scanner/misconfiguration/ ; https://trivy.dev/latest/docs/scanner/vulnerability/
- `trivy config --severity HIGH,CRITICAL <dir>` ; `trivy image --scanners vuln <image>`.
- Đừng quên initContainer.

<details><summary>Đáp án</summary>

Phần A:
```bash
cd /tmp/cks-507/manifests
trivy config --severity HIGH,CRITICAL .
```
Cả 2 file: bỏ `hostNetwork`, `hostPID`, `privileged`, volume `hostPath`; thêm securityContext ở **cả pod lẫn container** (chỉ đặt ở container thì KSV-0118 cấp pod vẫn còn). Ví dụ `agent.yaml` (làm tương tự cho `report.yaml`):
```yaml
apiVersion: apps/v1
kind: Deployment
metadata: {name: agent, namespace: cks-507}
spec:
  replicas: 1
  selector: {matchLabels: {app: agent}}
  template:
    metadata: {labels: {app: agent}}
    spec:
      securityContext:
        runAsNonRoot: true
        runAsUser: 10001
        runAsGroup: 10001
        seccompProfile: {type: RuntimeDefault}
      containers:
      - name: agent
        image: busybox:1.36
        command: ["sleep", "3600"]
        securityContext:
          allowPrivilegeEscalation: false
          readOnlyRootFilesystem: true
          capabilities: {drop: ["ALL"]}
```
`kubectl apply -f .`

Phần B:
```bash
kubectl -n cks-507 get pods -o jsonpath='{range .items[*]}{range .spec.initContainers[*]}{.image}{"\n"}{end}{range .spec.containers[*]}{.image}{"\n"}{end}{end}' | sort -u > /tmp/cks-507/images.txt
for i in $(cat /tmp/cks-507/images.txt); do
  trivy image -q --scanners vuln "$i" | grep -q CVE-2023-5363 && echo "$i"
done > /tmp/cks-507/vulnerable-images.txt
```
Kết quả: `alpine:3.18.4` (initContainer), `nginx:1.25.2-alpine`, `redis:7.2.1-alpine`.

Bẫy: bỏ sót initContainer; dùng `--severity HIGH,CRITICAL` khi tìm CVE (CVE cần tìm có thể ở mức khác, đừng lọc severity); `nginx:1.25.3-alpine` đã vá dù tên gần giống `1.25.2`.
</details>
