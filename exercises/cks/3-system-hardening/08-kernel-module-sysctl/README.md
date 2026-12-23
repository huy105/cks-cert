# Bài 3-08: Blacklist kernel module + sysctl hardening
**Domain:** System Hardening | **Độ khó:** Medium | **Thời gian:** 12 phút | **Chạm mục README:** 3.4, 3.5
**Context/Node:** context hiện tại, namespace `cks-308`. Thao tác thật làm trên **node** (tên node do `setup.sh` in ra, lưu ở annotation `cks-node` của namespace).

**Yêu cầu:** node Linux cho phép load/unload module (VM hoặc máy thật).

## Đề bài
Trên node, thực hiện:
1. Module `sctp` và `dccp` không được dùng. Gỡ khỏi kernel đang chạy và chặn **vĩnh viễn** cả hai đường: tự load theo alias và `modprobe <tên>` thủ công. Cấu hình đặt trong `/etc/modprobe.d/cks-blacklist.conf`. (Nếu `sctp` đã load sẵn và `modprobe -r` báo `Module is in use` thì chỉ cần cấu hình chặn, không reboot.)
2. Áp dụng các sysctl sau, có hiệu lực **ngay** và **sau reboot**, đặt trong `/etc/sysctl.d/99-cks-hardening.conf`:
```
net.ipv4.conf.all.accept_redirects=0
net.ipv4.conf.default.accept_redirects=0
net.ipv4.conf.all.send_redirects=0
net.ipv4.conf.all.log_martians=1
kernel.kptr_restrict=2
fs.suid_dumpable=0
```
3. Không làm hỏng networking của Kubernetes (giữ `net.ipv4.ip_forward=1`). Không reboot node.

**Truy cập node:** ssh vào node, hoặc dùng Pod đặc quyền `node-helper` (setup đã tạo, hostPath `/` ở `/host`, hostNetwork, hostPID):
```
kubectl -n cks-308 exec -it node-helper -- chroot /host sh
```

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 3-08

## Verify
`bash verify.sh`

## Gợi ý
- `man modprobe.d`, `man sysctl.d` (dùng được trên node).
- `blacklist` một mình chưa chặn được `modprobe <tên>`; xem thử bằng `modprobe -n -v sctp`.
- Áp dụng file sysctl: `sysctl --system` hoặc `sysctl -p <file>`.

<details><summary>Đáp án</summary>

```
cat > /etc/modprobe.d/cks-blacklist.conf <<'EOF'
blacklist sctp
blacklist dccp
install sctp /bin/false
install dccp /bin/false
EOF
modprobe -r dccp                   # gỡ từng module, 1 cái lỗi không kéo theo cái kia
modprobe -r sctp                   # "in use" nếu đã load sẵn: để tới lần reboot sau
lsmod | egrep 'sctp|dccp'
modprobe -n -v dccp                # install /bin/false

cat > /etc/sysctl.d/99-cks-hardening.conf <<'EOF'
net.ipv4.conf.all.accept_redirects=0
net.ipv4.conf.default.accept_redirects=0
net.ipv4.conf.all.send_redirects=0
net.ipv4.conf.all.log_martians=1
kernel.kptr_restrict=2
fs.suid_dumpable=0
EOF
sysctl --system
sysctl net.ipv4.ip_forward         # vẫn là 1
```
Bẫy: `blacklist` chỉ chặn load qua alias, muốn chặn hẳn cần `install <mod> /bin/false`; chỉ `sysctl -w` thì mất sau reboot; tắt `ip_forward` làm hỏng pod networking; `sctp` đã load trên node Kubernetes bị mỗi network namespace giữ refcount nên không gỡ nóng được. (Ubuntu có thể để `apport` ghi đè `fs.suid_dumpable` lúc boot; ngoài phạm vi bài.)
</details>
