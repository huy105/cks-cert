# Bài 6-09: Tìm workload đang truy cập /dev/mem
**Domain:** Monitoring, Logging & Runtime Security | **Độ khó:** Hard | **Thời gian:** 15 phút | **Chạm mục README:** 6.1, 6.2 (Detect malicious activity)
**Context/Node:** chạy bằng root (`sudo -i`) trên node có Falco, namespace `cks-609`.
**Yêu cầu:** Falco đã cài trên node (systemd service). Thiếu thì `setup.sh` in hướng dẫn cài và thoát với exit 3.

## Đề bài
Namespace `cks-609` có 3 deployment: `cpu`, `gpu`, `nvidia`. Một trong số đó chạy container liên tục mở `/dev/mem` (thiết bị truy cập bộ nhớ vật lý của node).

1. Dùng công cụ runtime detection (Falco) để tìm ra container vi phạm. Ghi ít nhất 1 dòng alert (có `/dev/mem` và tên container hoặc pod) vào `/root/cks-609/alert.log`.
2. Scale **chỉ** deployment vi phạm về `0` replica. Không xoá, không sửa 2 deployment còn lại.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 6-09

## Verify
`bash verify.sh`

## Gợi ý
- Đọc YAML không cho thấy ngay deployment nào xấu; hãy quan sát hành vi.
- Rule Falco trên `fd.name`; output thêm `%container.name` và `%k8s.pod.name`.
- https://falco.org/docs/reference/rules/supported-fields/

<details><summary>Đáp án</summary>

```bash
cat > /etc/falco/rules.d/cks-609.yaml <<'YAML'
- rule: CKS609 Dev Mem Access
  desc: Container opens /dev/mem
  condition: evt.type in (open, openat, openat2) and fd.name=/dev/mem and container
  output: "devmem file=%fd.name ns=%k8s.ns.name pod=%k8s.pod.name container=%container.name cmd=%proc.cmdline"
  priority: WARNING
YAML
systemctl restart falco-modern-bpf     # tên service: systemctl list-units 'falco*'
sleep 20
journalctl -u falco-modern-bpf --since '-15s' -o cat | grep 'devmem file=' | tee /root/cks-609/alert.log
kubectl -n cks-609 scale deploy <ten-deployment> --replicas=0
```
Cách khác để tìm (không viết rule): giải mã base64 trong `command` của từng deployment; nhưng đề thi muốn bạn dùng Falco và vẫn cần alert. Nếu alert chỉ có container id, dùng `crictl ps` / `crictl inspect <id>` (hoặc `kubectl get pods -o yaml | grep <id>`) để ra pod.

Bẫy hay gặp: xoá deployment thay vì scale 0; chỉ xoá pod (ReplicaSet tạo lại); scale nhầm cả 3.
</details>
