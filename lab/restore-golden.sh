#!/usr/bin/env bash
# Khôi phục VM về trạng thái golden (xoá mọi thay đổi). Tắt VM trước.
pkill -f 'qemu-system-aarch64.*cks-lab' 2>/dev/null; sleep 2
cp ~/cks-lab/golden/cks-lab-golden.qcow2 ~/cks-lab/vm/disk.qcow2 && echo "Đã restore golden. Chạy ~/cks-lab/run-vm.sh"
