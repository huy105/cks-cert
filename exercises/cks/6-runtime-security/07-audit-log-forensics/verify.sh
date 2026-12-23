#!/usr/bin/env bash
# Bài 6-07 verify (chạy bằng root)
set -u
NS=cks-607
D=/root/cks-607
PASS=0; TOTAL=0
chk(){ TOTAL=$((TOTAL+1)); if [ "$2" = "0" ]; then echo "[PASS] $1"; PASS=$((PASS+1)); else echo "[FAIL] $1"; fi; }
ans(){ [ "$(tr -d '[:space:]' 2>/dev/null < "$D/$1")" = "$2" ]; }

ans reader.txt dev-mallory;                                  chk "reader.txt: user đã đọc được db-credentials" $?
ans reader-ip.txt 203.0.113.45;                              chk "reader-ip.txt: source IP" $?
ans deleter.txt "system:serviceaccount:$NS:ci-runner";       chk "deleter.txt: identity đã xoá api-token" $?
ans deleter-ip.txt 198.51.100.7;                             chk "deleter-ip.txt: source IP" $?
ans exec-user.txt dev-eve;                                   chk "exec-user.txt: user đã exec vào payment-api-6f9c" $?
ans exec-ip.txt 172.16.5.99;                                 chk "exec-ip.txt: source IP" $?

SA="--as=system:serviceaccount:$NS:ci-runner"
can(){ kubectl auth can-i "$@" -n $NS $SA 2>/dev/null | grep -qx yes; }
kubectl get sa ci-runner -n $NS >/dev/null 2>&1 && ! can delete secrets && ! can get secrets && ! can list secrets
chk "ci-runner không còn get/list/delete được secrets" $?
can get pods && can list pods && can watch pods
chk "ci-runner vẫn get/list/watch được pods" $?

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
