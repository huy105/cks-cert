# Lab CKS local (QEMU, headless)

> **Chỉ dùng cho Mac Apple Silicon (arm64).** `run-vm.sh` dùng `qemu-system-aarch64`,
> `-accel hvf -cpu host` và firmware `edk2-aarch64`. Trên Intel Mac / Linux x86 phải đổi
> sang `qemu-system-x86_64`, firmware và accel tương ứng (chưa thử). `install-cks-lab.sh`
> có nhánh amd64 nhưng **chỉ được thử trên arm64**.

Đã thử: Ubuntu 24.04 arm64 cloud image, Kubernetes v1.33, containerd 2.2.1. Cấu hình VM: 4 CPU, 4GB RAM, disk 60GB.
Lưu ý: RAM 4GB khá sát khi chạy cùng lúc Falco, gVisor, Gatekeeper; nếu OOM thì tăng `-m` trong `run-vm.sh`.

## Dựng từ đầu
Mọi file lớn (image, disk, key) nằm ở `<repo>/images` (script tự tìm theo vị trí của nó, không cần copy).
```bash
brew install qemu
cd <repo>/images && mkdir -p dl vm seed
ssh-keygen -t ed25519 -N '' -f id_cks -C cks-lab
B=https://cloud-images.ubuntu.com/releases/noble/release
curl -fL -o dl/ubuntu.img $B/ubuntu-24.04-server-cloudimg-arm64.img      # kiểm SHA256SUMS cùng thư mục
cp dl/ubuntu.img vm/disk.qcow2 && qemu-img resize vm/disk.qcow2 60G
sed "s#__SSH_PUBKEY__#$(cat id_cks.pub)#" ../cks-cert/lab/user-data.template > seed/user-data
printf 'instance-id: cks-lab-1\nlocal-hostname: cks-lab\n' > seed/meta-data
hdiutil makehybrid -quiet -iso -joliet -default-volume-name cidata -o vm/seed.iso seed
../cks-cert/lab/run-vm.sh                # đợi ~1 phút cloud-init
```
**DNS:** nếu apt/cloud-init treo (DNS 10.0.2.3 của QEMU không phân giải được, hay gặp khi dùng VPN), vào VM đặt DNS:
`sudo mkdir -p /etc/systemd/resolved.conf.d && printf '[Resolve]\nDNS=8.8.8.8 1.1.1.1\n' | sudo tee /etc/systemd/resolved.conf.d/dns.conf && sudo systemctl restart systemd-resolved`
```bash
scp -P 2222 -i id_cks ../cks-cert/lab/install-cks-lab.sh cks@127.0.0.1:/tmp/
ssh -p 2222 -i id_cks cks@127.0.0.1 'sudo bash /tmp/install-cks-lab.sh'   # ~20 phút
```
Cài xong: `ssh ... sudo poweroff`, đợi QEMU tắt hẳn rồi `mkdir golden && cp vm/disk.qcow2 golden/cks-lab-golden.qcow2`.

## Dùng
```bash
<repo>/cks-cert/lab/run-vm.sh                          # bật (headless)
ssh -i <repo>/images/id_cks -p 2222 cks@127.0.0.1      # vào VM; kubectl đã trỏ sẵn
<repo>/cks-cert/lab/restore-golden.sh                  # reset về golden (tắt VM trước)
```
Bộ bài đẩy vào VM: `tar c exercises/cks | ssh ... 'mkdir -p ~/cks && tar x -C ~/cks'` rồi `bash run.sh setup 1-01`.

## Lưu ý
- Port SSH 2222 chỉ bind 127.0.0.1. User `cks` / mật khẩu `cks` — chỉ dùng local.
- IP node là 10.0.2.15 (user-mode networking); đổi kiểu mạng sẽ làm hỏng cert/advertise address của apiserver.
- Chỉ copy disk golden khi VM đã tắt hẳn (kiểm tra bằng `pgrep -f qemu-system`).
- Image gVisor đổi định dạng sang `gvisor.tar.bz2`; containerd 2.x dùng plugin `io.containerd.cri.v1.runtime` (script đã xử lý).
