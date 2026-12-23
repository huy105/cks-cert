#!/usr/bin/env bash
# Bài 6-09 cleanup: xoá namespace, khôi phục cấu hình Falco
set -u
kubectl delete ns cks-609 --ignore-not-found --wait=false >/dev/null 2>&1

CHANGED=0
for f in $(grep -ls '/dev/mem' /etc/falco/rules.d/*); do rm -f "$f"; CHANGED=1; done
for f in falco.yaml falco_rules.local.yaml; do
  BK=/root/cks-backup/609/$f
  if [ -f "$BK" ]; then
    cmp -s "$BK" /etc/falco/$f || { cp -p "$BK" /etc/falco/$f; CHANGED=1; }
  fi
done
if [ "$CHANGED" = 1 ] && command -v systemctl >/dev/null 2>&1; then
  for u in $(systemctl list-units 'falco*' --no-legend 2>/dev/null | awk '{print $1}' | grep '\.service$'); do systemctl restart "$u"; done
fi
rm -rf /root/cks-609 /root/cks-backup/609
echo "[OK] Đã dọn bài 6-09."
