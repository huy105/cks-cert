# Lab CKS local (QEMU, headless)

> **Chỉ dùng cho Mac Apple Silicon (arm64).** `run-vm.sh` dùng `qemu-system-aarch64`,
> `-accel hvf -cpu host` và firmware `edk2-aarch64`. Trên Intel Mac / Linux x86 phải đổi
> sang `qemu-system-x86_64`, firmware và accel tương ứng (chưa thử). `install-cks-lab.sh`
> có nhánh amd64 nhưng **chỉ được thử trên arm64**.

Đã thử: Ubuntu 24.04 arm64 cloud image, Kubernetes v1.33, containerd 2.2.1. Cấu hình VM: 4 CPU, 4GB RAM, disk 60GB.
Lưu ý: RAM 4GB khá sát khi chạy cùng lúc Falco, gVisor, Gatekeeper; nếu OOM thì tăng `-m` trong `run-vm.sh`.

## Dựng từ đầu
```bash
brew install qemu
mkdir -p ~/cks-lab/{dl,vm,seed} && cd ~/cks-lab
ssh-keygen -t ed25519 -N '' -f id_cks -C cks-lab
B=https://cloud-images.ubuntu.com/releases/noble/release
curl -fL -o dl/ubuntu.img $B/ubuntu-24.04-server-cloudimg-arm64.img      # kiểm SHA256SUMS cùng thư mục
cp dl/ubuntu.img vm/disk.qcow2 && qemu-img resize vm/disk.qcow2 60G
sed "s#__SSH_PUBKEY__#$(cat id_cks.pub)#" <repo>/lab/user-data.template > seed/user-data
printf 'instance-id: cks-lab-1\nlocal-hostname: cks-lab\n' > seed/meta-data
hdiutil makehybrid -quiet -iso -joliet -default-volume-name cidata -o vm/seed.iso seed
cp <repo>/lab/run-vm.sh <repo>/lab/restore-golden.sh ~/cks-lab/
~/cks-lab/run-vm.sh                      # đợi ~1 phút cloud-init
scp -P 2222 -i id_cks <repo>/lab/install-cks-lab.sh cks@127.0.0.1:/tmp/
ssh -p 2222 -i id_cks cks@127.0.0.1 'sudo bash /tmp/install-cks-lab.sh'   # ~5 phút
```
Cài xong: `ssh ... sudo poweroff`, đợi QEMU tắt hẳn rồi `mkdir golden && cp vm/disk.qcow2 golden/cks-lab-golden.qcow2`.

## Dùng
```bash
~/cks-lab/run-vm.sh                                   # bật (headless)
ssh -i ~/cks-lab/id_cks -p 2222 cks@127.0.0.1         # vào VM; kubectl đã trỏ sẵn
~/cks-lab/restore-golden.sh                           # reset về golden (tắt VM trước)
```
Bộ bài đẩy vào VM: `tar c exercises/cks | ssh ... 'mkdir -p ~/cks && tar x -C ~/cks'` rồi `bash run.sh setup 1-01`.

## Lưu ý
- Port SSH 2222 chỉ bind 127.0.0.1. User `cks` / mật khẩu `cks` — chỉ dùng local.
- IP node là 10.0.2.15 (user-mode networking); đổi kiểu mạng sẽ làm hỏng cert/advertise address của apiserver.
- Chỉ copy disk golden khi VM đã tắt hẳn (kiểm tra bằng `pgrep -f qemu-system`).
- Image gVisor đổi định dạng sang `gvisor.tar.bz2`; containerd 2.x dùng plugin `io.containerd.cri.v1.runtime` (script đã xử lý).
