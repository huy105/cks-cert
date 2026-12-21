#!/usr/bin/env bash
# Khôi phục VM về trạng thái golden (xoá mọi thay đổi). Tắt VM trước.
IMG="$(cd "$(dirname "$0")/../../images" && pwd)"
pkill -f 'qemu-system-aarch64.*disk.qcow2' 2>/dev/null; sleep 2
cp "$IMG/golden/cks-lab-golden.qcow2" "$IMG/vm/disk.qcow2" && echo "Đã restore golden. Chạy $(dirname "$0")/run-vm.sh"
