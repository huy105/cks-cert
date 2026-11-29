#!/usr/bin/env bash
# Bài 6-01 verify
set -u
F=/root/cks-601/shell-rule.yaml
DEF=/etc/falco/falco_rules.yaml
PASS=0; TOTAL=0
chk(){ TOTAL=$((TOTAL+1)); if [ "$2" = "0" ]; then echo "[PASS] $1"; PASS=$((PASS+1)); else echo "[FAIL] $1"; fi; }

if ! command -v falco >/dev/null 2>&1; then echo "[SKIP] Không có falco trên máy này"; exit 3; fi

validate(){ # $1 = file
  if [ -f "$DEF" ]; then falco -V "$DEF" -V "$1" >/dev/null 2>&1; else falco -V "$1" >/dev/null 2>&1; fi
}

[ -f "$F" ] && validate "$F"; chk "falco --validate thành công với $F" $?
grep -qE '^[[:space:]]*priority:[[:space:]]*WARNING[[:space:]]*$' "$F" 2>/dev/null; chk "priority = WARNING" $?
( grep -q 'Shell spawned in container' "$F" && grep -q '%user.name' "$F" && grep -q '%container.name' "$F" && grep -q '%proc.cmdline' "$F" ) 2>/dev/null
chk "output có tiền tố 'Shell spawned in container' + user.name, container.name, proc.cmdline" $?
( grep -qw 'ash' "$F" && grep -qw 'bash' "$F" && grep -qw 'sh' "$F" ) 2>/dev/null || grep -q 'shell_binaries' "$F" 2>/dev/null
chk "rule phát hiện sh, bash, ash" $?

DEPLOYED=$(grep -l 'Shell Spawned In Container' /etc/falco/rules.d/*.yaml /etc/falco/falco_rules.local.yaml 2>/dev/null | head -1)
if [ -n "$DEPLOYED" ]; then validate "$DEPLOYED"; else false; fi
chk "rule đã được triển khai trong /etc/falco (rules.d hoặc falco_rules.local.yaml) và hợp lệ" $?

if command -v journalctl >/dev/null 2>&1; then
  journalctl -u 'falco*' --since '-5 min' --no-pager 2>/dev/null | grep -q 'Shell spawned'
  chk "Falco đang chạy rule mới (log có 'Shell spawned' trong 5 phút gần nhất)" $?
else
  echo "[SKIP] không có journalctl, bỏ qua kiểm tra alert thực tế"
fi

OFF=$(cat /root/cks-backup/601-offender 2>/dev/null)
ANS=$(tr -d '[:space:]' < /root/cks-601/offender.txt 2>/dev/null)
[ -n "$OFF" ] && [ "$ANS" = "$OFF" ]; chk "offender.txt chứa đúng pod vi phạm" $?
kubectl get pod "$OFF" -n cks-601 >/dev/null 2>&1; chk "pod vi phạm chưa bị xoá" $?

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
