#!/usr/bin/env bash
# Bài 6-01 cleanup
set -u
kubectl delete ns cks-601 --ignore-not-found --wait=false >/dev/null 2>&1

CHANGED=0
for f in $(grep -l 'Shell Spawned In Container' /etc/falco/rules.d/*.yaml 2>/dev/null); do rm -f "$f"; CHANGED=1; done
BK=/root/cks-backup/falco_rules.local.yaml.601
if [ -f "$BK" ]; then cp "$BK" /etc/falco/falco_rules.local.yaml; CHANGED=1; rm -f "$BK"
elif [ -f "$BK.none" ]; then
  if grep -q 'Shell Spawned In Container' /etc/falco/falco_rules.local.yaml 2>/dev/null; then : > /etc/falco/falco_rules.local.yaml; CHANGED=1; fi
  rm -f "$BK.none"
fi
if [ "$CHANGED" = 1 ] && command -v systemctl >/dev/null 2>&1; then
  for u in $(systemctl list-units 'falco*' --no-legend 2>/dev/null | awk '{print $1}' | grep '\.service$'); do systemctl restart "$u"; done
fi
rm -rf /root/cks-601 /root/cks-backup/601-offender
echo "[OK] Đã dọn bài 6-01."
