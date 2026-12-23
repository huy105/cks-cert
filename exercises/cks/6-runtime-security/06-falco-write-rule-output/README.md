# Bài 6-06: Viết rule Falco với output format chính xác và thu thập sự kiện
**Domain:** Monitoring, Logging & Runtime Security | **Độ khó:** Hard | **Thời gian:** 20 phút | **Chạm mục README:** 6.1, 6.2
**Context/Node:** chạy bằng root (`sudo -i`) trên node có Falco, namespace `cks-606`.
**Yêu cầu:** Falco đã cài trên node (systemd service). Thiếu thì `setup.sh` in hướng dẫn cài và thoát với exit 3.

## Đề bài
Trong namespace `cks-606` có các pod đang chạy. Đội bảo mật muốn giám sát việc spawn shell và chạy package manager bên trong container.

1. Viết **rule mới** trong `/etc/falco/rules.d/` (file tuỳ đặt tên) hoặc `/etc/falco/falco_rules.local.yaml`. Không sửa `/etc/falco/falco_rules.yaml`.
2. Rule phải alert khi **trong container** có process mới được thực thi là:
   - shell: `sh`, `bash`, `ash`, `dash`, `zsh`; hoặc
   - package manager: `apk`, `apt`, `apt-get`, `dpkg`, `yum`, `dnf`, `pip`.
3. Priority `WARNING`. Output phải **đúng** thứ tự và ký tự phân cách sau (không thêm khoảng trắng quanh `|`):
   ```
   CKS606|<thời gian sự kiện>|<namespace>|<pod>|<container>|<user>|<command line đầy đủ>
   ```
4. Cho Falco chạy rule, thu thập sự kiện **của namespace `cks-606`** trong ít nhất 30 giây và ghi vào `/root/cks-606/events.log`: mỗi dòng một sự kiện, dòng chứa chuỗi output ở trên (giữ tiền tố thời gian/priority của Falco cũng được). File phải có ít nhất 4 dòng, gồm cả sự kiện shell và package manager.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 6-06

## Verify
`bash verify.sh`   (chạy bằng root; script tự `kubectl exec` để sinh sự kiện mới)

## Gợi ý
- Liệt kê field: `falco --list=syscall`, `falco --list | grep k8s`. Macro `spawned_process`, `container` đã có sẵn trong rule mặc định.
- Falco mặc định `rule_matching: first`: mỗi sự kiện chỉ khớp rule **đầu tiên** theo thứ tự nạp file.
- https://falco.org/docs/concepts/rules/basic-elements/ và https://falco.org/docs/reference/rules/supported-fields/

<details><summary>Đáp án</summary>

```bash
cat > /etc/falco/rules.d/cks-606.yaml <<'YAML'
- list: cks606_procs
  items: [sh, bash, ash, dash, zsh, apk, apt, apt-get, dpkg, yum, dnf, pip]

- rule: CKS606 Shell Or Package Manager In Container
  desc: Shell or package manager executed in a container
  condition: spawned_process and container and proc.name in (cks606_procs)
  output: "CKS606|%evt.time|%k8s.ns.name|%k8s.pod.name|%container.name|%user.name|%proc.cmdline"
  priority: WARNING
  tags: [cks]
YAML
falco -V /etc/falco/falco_rules.yaml -V /etc/falco/rules.d/cks-606.yaml
systemctl list-units 'falco*'            # vd falco-modern-bpf
systemctl restart falco-modern-bpf
sleep 60                                  # đợi Falco khởi động xong và gom đủ sự kiện
journalctl -u falco-modern-bpf --since '-60s' -o cat | grep 'CKS606|[^|]*|cks-606|' > /root/cks-606/events.log
cat /root/cks-606/events.log
```

Bẫy hay gặp:
- Output nhiều dòng bằng `>` sẽ chèn khoảng trắng vào giữa; viết một dòng trong dấu nháy kép.
- Falco mới tự nối thêm `container_id=... ` vào cuối output (`append_output.suggested_output`), không sao vì format của đề nằm phía trước.
- `%k8s.pod.name` cần plugin `container` (mặc định đã bật).
- Vì `rule_matching: first`, nếu rule mặc định (vd "Terminal shell in container" khi `exec -it`) khớp trước thì rule của bạn không bắn cho sự kiện đó.
</details>
