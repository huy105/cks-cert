# Lab CKS trên Windows x86_64 + VirtualBox

Thay cho QEMU/HVF của README.md (chỉ Mac arm64). Cùng `install-cks-lab.sh` (nhánh amd64) và `user-data.template`.

- VM `cks-full-tool`: Ubuntu 24.04 amd64 cloud image (.vmdk → VDI 60GB), 4 CPU, 4GB RAM, EFI, NAT (virtio) + port-forward `127.0.0.1:2222 -> 22`.
  NAT giữ IP node 10.0.2.15 như bản QEMU (không đổi kiểu mạng, kẻo hỏng cert apiserver).
- Thư mục làm việc: `D:\vm\cks-lab` (dl/, vm/disk.vdi + seed.iso, id_cks key). VM nằm ở `D:\vm\vms\cks-full-tool`.
- Golden = VirtualBox snapshot tên `golden` (chụp khi VM đã tắt).

```powershell
.\vbox-run-vm.ps1                                  # bật
ssh -i D:\vm\cks-lab\id_cks -p 2222 cks@127.0.0.1  # vào VM (user cks / pass cks)
.\vbox-restore-golden.ps1                          # reset về golden
```
Đẩy bài: `tar c exercises/cks | ssh -p 2222 -i D:\vm\cks-lab\id_cks cks@127.0.0.1 'mkdir -p ~/cks && tar x -C ~/cks'`
