# Bài 3-06: Tìm process đáng ngờ mở port lạ trên node
**Domain:** System Hardening | **Độ khó:** Medium | **Thời gian:** 10 phút | **Chạm mục README:** 3.3, 3.4
**Context/Node:** context hiện tại, namespace `cks-306`. Thao tác thật làm trên **node** (tên node do `setup.sh` in ra, lưu ở annotation `cks-node` của namespace).

**Yêu cầu:** node dùng systemd, có `ss` (hoặc `lsof`).

## Đề bài
Đội security báo: trên node có một process không rõ nguồn gốc đang **listen một TCP port bất thường** (không thuộc Kubernetes, etcd, containerd, CNI, sshd, systemd-resolved hay Falco).

1. Tìm port và process đó.
2. Ghi **đường dẫn tuyệt đối của file binary** đang chạy vào file `/opt/cks-lab-306/binary-path.txt` trên node (chỉ 1 dòng).
3. Dừng process và đảm bảo nó **không tự chạy lại** (kể cả sau reboot).
4. Xoá file binary.

Không được dừng hoặc sửa bất kỳ service thật nào của node.

**Truy cập node:** ssh vào node, hoặc dùng Pod đặc quyền `node-helper` (setup đã tạo, hostPath `/` ở `/host`, hostNetwork, hostPID):
```
kubectl -n cks-306 exec -it node-helper -- chroot /host sh
```

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 3-06

## Verify
`bash verify.sh`

## Gợi ý
- `ss -tlnp` hoặc `lsof -nP -iTCP -sTCP:LISTEN`; đường dẫn binary thật: `ls -l /proc/<PID>/exe` (đừng tin tên process).
- Process bị kill mà sống lại ngay: tìm unit quản lý nó bằng `systemctl status <PID>`.

<details><summary>Đáp án</summary>

```
ss -tlnp                              # thấy 1 port lạ, process tên "kworkerd"
# (hoặc) lsof -nP -iTCP -sTCP:LISTEN
ls -l /proc/<PID>/exe                 # -> /usr/local/sbin/kworkerd
echo /usr/local/sbin/kworkerd > /opt/cks-lab-306/binary-path.txt
systemctl status <PID>                # -> node-metrics-agent.service
systemctl disable --now node-metrics-agent.service
rm /usr/local/sbin/kworkerd
rm /etc/systemd/system/node-metrics-agent.service && systemctl daemon-reload   # tuỳ chọn
ss -tlnp                              # port đã đóng
```
Bẫy: `kworker` thật là kernel thread, không bao giờ listen port và không có file `/proc/<PID>/exe`; tên trong `ps` (argv[0]) có thể giả nên phải dùng `/proc/<PID>/exe`; chỉ `kill` thì `Restart=always` dựng lại ngay; quên `disable` thì reboot lại chạy.
</details>
