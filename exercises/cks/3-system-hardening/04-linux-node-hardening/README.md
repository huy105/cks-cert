# Bài 3-04: Linux hardening trên node (SUID, key, service thừa, user)
**Domain:** System Hardening | **Độ khó:** Hard | **Thời gian:** 15 phút | **Chạm mục README:** 3.4
**Context/Node:** context hiện tại, namespace `cks-304` (chỉ chứa Pod helper). Mọi thao tác thật làm trên **node** (tên node: annotation `cks-node` của namespace, `setup.sh` in ra). Để an toàn, mọi file lab nằm trong `/opt/cks-lab-304/`, không đụng `/etc/kubernetes`.

**Yêu cầu:** node dùng systemd (`systemctl`), có `useradd`/`userdel`/`passwd`. Nếu không, setup in `[SKIP]`.

## Đề bài
Kiểm toán bảo mật 1 node, xử lý 4 phát hiện sau:
1. **SUID thừa:** trong `/opt/cks-lab-304/bin/` có nhiều binary bị set SUID. Chỉ `legit-su` được giữ SUID; gỡ SUID của tất cả file còn lại (không đổi owner, không xoá file).
2. **Private key lỏng quyền:** các file `/opt/cks-lab-304/pki/*.key` đang `666` và owner `65534`. Đặt về `root:root`, mode `600`. File `*.crt` giữ nguyên (`644`).
3. **Service thừa:** unit `cks-legacy-ftp.service` đang chạy và lắng nghe TCP `2121`. Dừng service, đảm bảo không tự bật lại khi reboot (disable hoặc mask), và cổng 2121 không còn listen.
4. **User:**
   - `svc-legacy`: khoá password và đổi shell thành `nologin` (giữ tài khoản);
   - `intern`: xoá hẳn user cùng home directory.

**Truy cập node:** ssh vào node, hoặc dùng Pod đặc quyền `node-helper` (hostPath `/` ở `/host`, hostNetwork, hostPID):
```
kubectl -n cks-304 exec -it node-helper -- chroot /host sh
```
(Lưu ý: nếu `systemctl` báo không kết nối được bus khi dùng chroot, hãy ssh vào node thật.)

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 3-04

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/concepts/security/security-checklist/ (✅); trên terminal dùng `man`/`--help`.
- `find /opt/cks-lab-304 -perm -4000 -type f`; `ss -tlnp | grep 2121`; `systemctl status cks-legacy-ftp`; `passwd -S svc-legacy`.

<details><summary>Đáp án</summary>

```
# 1. SUID
find /opt/cks-lab-304/bin -perm -4000 -type f ! -name legit-su -exec chmod u-s {} +
# 2. keys
chown root:root /opt/cks-lab-304/pki/*.key
chmod 600 /opt/cks-lab-304/pki/*.key
# 3. service
systemctl disable --now cks-legacy-ftp.service
systemctl mask cks-legacy-ftp.service        # tuỳ chọn, chặn hẳn
ss -tlnp | grep 2121                          # phải trống
# 4. users
passwd -l svc-legacy
usermod -s /usr/sbin/nologin svc-legacy       # RHEL: /sbin/nologin
userdel -r intern
```
Bẫy: `chmod -s` bỏ cả SGID (không sai nhưng dùng `u-s` cho chính xác); `systemctl stop` mà quên `disable` thì reboot lại bật; `chmod 600` mà chưa `chown` vẫn để nguyên owner sai; `userdel` không có `-r` để lại home; `passwd -l` chỉ khoá password, vẫn login được bằng ssh key/shell nếu không đổi shell.
</details>
