# Bài 3-09: Harden Docker daemon (mô phỏng)
**Domain:** System Hardening | **Độ khó:** Medium | **Thời gian:** 12 phút | **Chạm mục README:** 3.4, 3.6
**Context/Node:** context hiện tại, namespace `cks-309`. Thao tác thật làm trên **node** (tên node do `setup.sh` in ra, lưu ở annotation `cks-node` của namespace).

**Yêu cầu:** node có `jq`.

## Đề bài
Cluster này dùng containerd và **không có Docker**. Cấu hình Docker của một build host được giả lập trong `/opt/cks-lab-309/` trên node. **Không cài Docker**, không sửa `/etc/group` hay systemd thật; chỉ sửa file trong thư mục lab:

| File lab | Tương ứng trên host thật |
|---|---|
| `etc/docker/daemon.json` | `/etc/docker/daemon.json` |
| `systemd/docker.service` | `/usr/lib/systemd/system/docker.service` |
| `systemd/docker.socket` | `/usr/lib/systemd/system/docker.socket` |
| `etc/group` | `/etc/group` |

1. Docker API không được listen TCP (`2375`). Chỉ dùng unix socket local, và cấu hình phải start được (không khai báo host trùng ở hai nơi).
2. Docker socket phải thuộc group `root`, user khác không truy cập được.
3. Gỡ user `developer` khỏi group `docker`; giữ nguyên các thành viên và group khác.
4. Trong `daemon.json`: tắt inter-container communication, bật `no-new-privileges`, giữ cấu hình log.
5. `daemon.json` phải là `root:root`, mode `644`.

**Truy cập node:** ssh vào node, hoặc dùng Pod đặc quyền `node-helper` (setup đã tạo, hostPath `/` ở `/host`, hostNetwork, hostPID):
```
kubectl -n cks-309 exec -it node-helper -- chroot /host sh
```

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 3-09

## Verify
`bash verify.sh`

## Gợi ý
- https://docs.docker.com/engine/security/ (khi thi thật chỉ dùng tài liệu được phép; ôn trước, hoặc `man dockerd`).
- Kiểm tra JSON: `jq . daemon.json`.

<details><summary>Đáp án</summary>

```
cd /opt/cks-lab-309
cat > etc/docker/daemon.json <<'EOF'
{
  "group": "root",
  "icc": false,
  "no-new-privileges": true,
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m" }
}
EOF
chown root:root etc/docker/daemon.json && chmod 644 etc/docker/daemon.json
sed -i 's# -H tcp://0.0.0.0:2375##' systemd/docker.service
sed -i 's/^SocketGroup=.*/SocketGroup=root/; s/^SocketMode=.*/SocketMode=0660/' systemd/docker.socket
sed -i '/^docker:/{s/\bdeveloper,//}' etc/group
```
Trên host thật:
```
gpasswd -d developer docker
systemctl daemon-reload && systemctl restart docker.socket docker
ss -tlnp | grep 2375      # trống
ls -l /run/docker.sock    # srw-rw---- root root
```
Bẫy: `hosts` trong daemon.json cùng với `-H` trong unit làm dockerd không start; thành viên group `docker` tương đương root trên host; user đã login phải logout thì group mới mất hiệu lực; khi dùng socket activation, quyền socket do `docker.socket` quyết định.
</details>
