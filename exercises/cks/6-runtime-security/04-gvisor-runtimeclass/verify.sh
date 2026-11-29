#!/usr/bin/env bash
# Bài 6-04 verify
set -u
NS=cks-604
PASS=0; TOTAL=0
chk(){ TOTAL=$((TOTAL+1)); if [ "$2" = "0" ]; then echo "[PASS] $1"; PASS=$((PASS+1)); else echo "[FAIL] $1"; fi; }

H=$(kubectl get runtimeclass gvisor -o jsonpath='{.handler}' 2>/dev/null)
[ "$H" = "runsc" ]; chk "RuntimeClass gvisor có handler = runsc" $?

RC=$(kubectl -n $NS get deploy sandboxed-app -o jsonpath='{.spec.template.spec.runtimeClassName}' 2>/dev/null)
[ "$RC" = "gvisor" ]; chk "sandboxed-app dùng runtimeClassName gvisor" $?

kubectl -n $NS rollout status deploy/sandboxed-app --timeout=90s >/dev/null 2>&1; chk "sandboxed-app rollout xong, pod Ready" $?

kubectl -n $NS exec deploy/sandboxed-app -- dmesg 2>/dev/null | grep -qi 'gvisor'
chk "dmesg trong sandboxed-app hiển thị gVisor (thật sự chạy trong sandbox)" $?

NRC=$(kubectl -n $NS get deploy normal-app -o jsonpath='{.spec.template.spec.runtimeClassName}' 2>/dev/null)
[ -z "$NRC" ] && kubectl -n $NS rollout status deploy/normal-app --timeout=60s >/dev/null 2>&1
chk "normal-app không dùng runtimeClassName và vẫn chạy" $?

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
