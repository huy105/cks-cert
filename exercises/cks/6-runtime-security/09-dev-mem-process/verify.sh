#!/usr/bin/env bash
# Bài 6-09 verify (chạy bằng root)
set -u
NS=cks-609
K="kubectl -n $NS"
PASS=0; TOTAL=0
chk(){ TOTAL=$((TOTAL+1)); if [ "$2" = "0" ]; then echo "[PASS] $1"; PASS=$((PASS+1)); else echo "[FAIL] $1"; fi; }

BAD=$(cat /root/cks-backup/609/bad 2>/dev/null)
[ -n "$BAD" ] || { echo "[SKIP] Chưa chạy setup.sh"; exit 3; }

[ "$($K get deploy "$BAD" -o jsonpath='{.spec.replicas}' 2>/dev/null)" = "0" ]
chk "deployment truy cập /dev/mem đã được scale về 0 (không xoá)" $?
if [ "$($K get deploy "$BAD" -o jsonpath='{.spec.replicas}' 2>/dev/null)" = "0" ]; then
  for _ in $(seq 1 30); do [ -z "$($K get pods -l app=$BAD -o name 2>/dev/null)" ] && break; sleep 2; done
fi
kubectl get ns $NS >/dev/null 2>&1 && [ -z "$($K get pods -l app=$BAD -o name 2>/dev/null)" ]
chk "không còn pod vi phạm đang chạy" $?
for a in cpu gpu nvidia; do
  [ "$a" = "$BAD" ] && continue
  $K rollout status deploy/$a --timeout=60s >/dev/null 2>&1
  [ "$($K get deploy $a -o jsonpath='{.spec.replicas}/{.status.readyReplicas}' 2>/dev/null)" = "1/1" ]
  chk "deployment vô tội '$a' vẫn chạy 1 replica" $?
done
grep '/dev/mem' /root/cks-609/alert.log 2>/dev/null | grep -Eq "(^|[^a-z0-9-])$BAD(-worker|-[a-z0-9]+-[a-z0-9]{5})([^a-z0-9-]|$)"
chk "alert.log chứa alert Falco về /dev/mem chỉ ra đúng container/pod vi phạm" $?

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
