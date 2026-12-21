#!/usr/bin/env bash
# Boot cks-lab VM headless (HVF). SSH: ssh -p 2222 -i <repo>/images/id_cks cks@127.0.0.1
IMG="$(cd "$(dirname "$0")/../../images" && pwd)"
cd "$IMG/vm"
exec qemu-system-aarch64 -machine virt,highmem=on -accel hvf -cpu host -smp 4 -m 4096 \
 -bios "$(brew --prefix)/share/qemu/edk2-aarch64-code.fd" \
 -drive if=virtio,file=disk.qcow2,format=qcow2 \
 -drive if=virtio,file=seed.iso,format=raw,media=cdrom,readonly=on \
 -netdev user,id=n0,hostfwd=tcp:127.0.0.1:2222-:22 -device virtio-net-pci,netdev=n0 \
 -device virtio-rng-pci -display none -serial file:serial.log -daemonize -pidfile qemu.pid "$@"
