# Bài 6-01: Sửa rule Falco và tìm pod vi phạm
**Domain:** Monitoring, Logging & Runtime Security | **Độ khó:** Medium | **Thời gian:** 15 phút | **Chạm mục README:** 6.1
**Context/Node:** chạy trên node có Falco (control-plane hoặc worker chạy được `kubectl`), namespace `cks-601`.
**Yêu cầu:** Falco đã cài trên node (`falco` + service systemd). Thiếu thì `setup.sh` in hướng dẫn cài và thoát với exit 3.

## Đề bài
Một đồng nghiệp viết dở rule Falco tại `/root/cks-601/shell-rule.yaml` để phát hiện shell chạy trong container, nhưng rule đang lỗi và alert thiếu thông tin. Namespace `cks-601` có 3 pod (`app-a`, `app-b`, `app-c`), trong đó đúng 1 pod thỉnh thoảng spawn shell.

1. Sửa `/root/cks-601/shell-rule.yaml` để `falco --validate` (kèm file rule mặc định `/etc/falco/falco_rules.yaml`) chạy thành công. Không viết lại từ đầu, chỉ bổ sung phần thiếu.
2. Rule phải: có priority `WARNING`; output bắt đầu bằng `Shell spawned in container` và chứa `%user.name`, `%container.name`, `%proc.cmdline`; phát hiện được ít nhất `sh`, `bash`, `ash`.
3. Triển khai rule lên Falco (đặt trong `/etc/falco/rules.d/` hoặc `/etc/falco/falco_rules.local.yaml`), restart Falco, đảm bảo alert thật sự xuất hiện trong log.
4. Dựa vào alert, xác định **pod** vi phạm và ghi tên pod vào `/root/cks-601/offender.txt` (chỉ tên pod, 1 dòng). Không xoá pod.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 6-01

## Verify
`bash verify.sh`

## Gợi ý
- Alert Falco chỉ có tên container, hãy ánh xạ container sang pod bằng `kubectl get pods -o custom-columns`.
- Macro `spawned_process`, `container` nằm trong file rule mặc định, nên validate cùng file đó: `falco -V <default> -V <file>`.
- https://falco.org/docs/concepts/rules/basic-elements/ và https://falco.org/docs/reference/rules/supported-fields/

<details><summary>Đáp án</summary>

Lỗi trong file mẫu: (1) list `shell_names` được dùng nhưng chưa định nghĩa, (2) output thiếu `container.name`, `proc.cmdline`, (3) priority `INFO`.
List phải được khai báo **trước** rule dùng nó.

```yaml
- list: shell_names
  items: [sh, bash, ash, dash, zsh]

- rule: Shell Spawned In Container
  desc: Detect shell spawned inside a container
  condition: >
    spawned_process and container and proc.name in (shell_names)
  output: >
    Shell spawned in container (user=%user.name container=%container.name
    image=%container.image.repository cmd=%proc.cmdline pod=%k8s.pod.name ns=%k8s.ns.name)
  priority: WARNING
  tags: [cks]
```
```bash
falco -V /etc/falco/falco_rules.yaml -V /root/cks-601/shell-rule.yaml
cp /root/cks-601/shell-rule.yaml /etc/falco/rules.d/cks-601.yaml
systemctl list-units 'falco*'            # tìm tên service, vd falco-modern-bpf
systemctl restart falco-modern-bpf
journalctl -u 'falco*' --since '-2min' | grep 'Shell spawned'
kubectl get pods -n cks-601 -o custom-columns=POD:.metadata.name,CTR:.spec.containers[*].name
echo <pod> > /root/cks-601/offender.txt
```
Bẫy: chỉ validate file riêng sẽ báo thiếu macro `spawned_process`; `kubectl exec` của chính bạn cũng sinh alert (nhiễu), pod thật sự là pod có alert lặp lại đều đặn.
</details>
