#!/usr/bin/env bash
# Bài 6-08 verify
set -u
NS=cks-608
K="kubectl -n $NS"
PASS=0; TOTAL=0
chk(){ TOTAL=$((TOTAL+1)); if [ "$2" = "0" ]; then echo "[PASS] $1"; PASS=$((PASS+1)); else echo "[FAIL] $1"; fi; }

gone(){ kubectl get ns $NS >/dev/null 2>&1 && ! $K get pod "$1" >/dev/null 2>&1; }
kept(){ [ "$($K get pod "$1" -o jsonpath='{.status.phase}' 2>/dev/null)" = "Running" ] && [ -z "$($K get pod "$1" -o jsonpath='{.metadata.deletionTimestamp}')" ]; }
for p in billing search reports; do gone $p; chk "pod không immutable '$p' đã bị xoá" $?; done
for p in api payments; do kept $p; chk "pod immutable '$p' được giữ nguyên" $?; done

# $1 = deployment: kiểm tra thực tế trên mọi pod đang chạy
immutable(){
  $K rollout status deploy/$1 --timeout=90s >/dev/null 2>&1 || return 1
  local pods p cap n=0
  pods=$($K get pods -l app=$1 -o jsonpath='{range .items[?(@.status.phase=="Running")]}{.metadata.name}{" "}{.metadata.deletionTimestamp}{"\n"}{end}' | awk 'NF==1{print $1}')
  for p in $pods; do
    n=$((n+1))
    [ "$($K get pod $p -o jsonpath='{.spec.containers[0].securityContext.readOnlyRootFilesystem}')" = "true" ] || return 1
    $K exec $p -- true >/dev/null 2>&1 || return 1
    $K exec $p -- touch /etc/verify-probe >/dev/null 2>&1 && return 1
    cap=$($K exec $p -- awk '/^CapEff/{print $2}' /proc/1/status 2>/dev/null)
    case "$cap" in ""|*ffffffff*) return 1;; esac
  done
  [ "$n" -gt 0 ]
}

immutable web; chk "web: root filesystem read-only, không privileged" $?
[ "$($K get deploy web -o jsonpath='{.status.readyReplicas}' 2>/dev/null)" = "2" ] && $K exec deploy/web -- wget -qO- -T 3 http://127.0.0.1 >/dev/null 2>&1
chk "web: đủ 2 replica Ready và nginx phục vụ request" $?

immutable logger; chk "logger: root filesystem read-only, không privileged" $?
A=$($K exec deploy/logger -- sh -c 'wc -l < /var/log/app/app.log' 2>/dev/null); sleep 5
B=$($K exec deploy/logger -- sh -c 'wc -l < /var/log/app/app.log' 2>/dev/null)
[ -n "$A" ] && [ -n "$B" ] && [ "$B" -gt "$A" ] && $K exec deploy/logger -- test -s /tmp/heartbeat >/dev/null 2>&1
chk "logger: vẫn ghi được /var/log/app/app.log và /tmp/heartbeat" $?
V=$($K get deploy logger -o jsonpath='{.spec.template.spec.volumes[*].emptyDir}' 2>/dev/null)
[ -n "$V" ]; chk "logger: dùng emptyDir cho chỗ cần ghi" $?

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
