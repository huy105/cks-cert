#!/usr/bin/env bash
# Bài 6-05 verify
set -u
NS=cks-605
PASS=0; TOTAL=0
chk(){ TOTAL=$((TOTAL+1)); if [ "$2" = "0" ]; then echo "[PASS] $1"; PASS=$((PASS+1)); else echo "[FAIL] $1"; fi; }
K="kubectl -n $NS"

BAD=$(cat /root/cks-backup/605-bad-pod 2>/dev/null)
ANS=$(tr -d '[:space:]' < /root/cks-605/suspicious-pod.txt 2>/dev/null)
[ -n "$BAD" ] && [ "$ANS" = "$BAD" ]; chk "suspicious-pod.txt chứa đúng tên pod chạy xmrig" $?

if ! $K get deploy report-gen >/dev/null 2>&1 && [ -z "$($K get pods -l app=report-gen -o name 2>/dev/null)" ]; then R=0; else R=1; fi
chk "deployment report-gen đã bị xoá, không còn pod độc hại" $R

# frontend
FS=$($K get deploy frontend -o jsonpath='{.spec.template.spec.containers[*].securityContext.readOnlyRootFilesystem}' 2>/dev/null)
[ -n "$FS" ] && ! printf '%s' "$FS" | grep -qv true; chk "frontend: readOnlyRootFilesystem: true" $?
$K rollout status deploy/frontend --timeout=90s >/dev/null 2>&1 && $K exec deploy/frontend -- wget -qO- -T 3 http://127.0.0.1 >/dev/null 2>&1
chk "frontend vẫn Ready và nginx phục vụ request" $?
if $K exec deploy/frontend -- sh -c 'touch /etc/verify-probe' >/dev/null 2>&1; then W=1; else W=0; fi
chk "frontend: không ghi được vào root filesystem" $W

# backend
PR=$($K get deploy backend -o jsonpath='{.spec.template.spec.containers[0].securityContext.privileged}' 2>/dev/null)
AP=$($K get deploy backend -o jsonpath='{.spec.template.spec.containers[0].securityContext.allowPrivilegeEscalation}' 2>/dev/null)
[ "$PR" != "true" ] && [ "$AP" = "false" ]; chk "backend: privileged không bật, allowPrivilegeEscalation: false" $?
$K rollout status deploy/backend --timeout=90s >/dev/null 2>&1 && ! $K exec deploy/backend -- grep CapEff /proc/1/status 2>/dev/null | grep -qi 'ffffffff'
chk "backend Ready và thực tế không còn capability đầy đủ (không privileged)" $?

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
