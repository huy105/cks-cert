#!/usr/bin/env bash
set -u
DIR=/tmp/cks-509
KEY=/var/tmp/.cks-509-key
BINS="kube-apiserver kube-controller-manager kube-scheduler kube-proxy kubelet kubectl kubeadm"

rm -rf "$DIR" "$KEY"; mkdir -p "$DIR/bin"
for b in $BINS; do
  { printf '#!/bin/sh\necho "%s v1.33.0"\n' "$b"; head -c 65536 /dev/urandom; } > "$DIR/bin/$b"
  chmod +x "$DIR/bin/$b"
done
( cd "$DIR/bin" && sha512sum $BINS > ../SHA512SUMS )

# sửa đổi ngẫu nhiên 2 file (chỉ thêm vài byte)
BAD=" $(printf '%s\n' $BINS | shuf -n 2 | tr '\n' ' ')"
for b in $BAD; do printf 'x' >> "$DIR/bin/$b"; done

{
  echo "SUMS $(sha512sum "$DIR/SHA512SUMS" | awk '{print $1}')"
  for b in $BINS; do
    case "$BAD" in *" $b "*) s=bad ;; *) s=good ;; esac
    echo "$b $s $(sha512sum "$DIR/bin/$b" | awk '{print $1}')"
  done
} | base64 > "$KEY"
echo "[OK] Setup xong: $DIR/bin và $DIR/SHA512SUMS."
