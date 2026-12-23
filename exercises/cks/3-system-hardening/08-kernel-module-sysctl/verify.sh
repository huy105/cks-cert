#!/usr/bin/env bash
set -u
NS=cks-308
HELPER=node-helper
PASS=0; TOTAL=0
chk() { local d="$1"; shift; TOTAL=$((TOTAL+1)); if "$@" >/dev/null 2>&1; then PASS=$((PASS+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }
finish() { echo "SCORE $PASS/$TOTAL"; [ "$PASS" -eq "$TOTAL" ]; exit $?; }

command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }
NODE=$(kubectl get ns "$NS" -o jsonpath='{.metadata.annotations.cks-node}' 2>/dev/null)
[ -z "$NODE" ] && { echo "[SKIP] chưa chạy setup.sh"; exit 0; }
kubectl -n "$NS" get pod "$HELPER" >/dev/null 2>&1 || { echo "[SKIP] thiếu node-helper, chạy lại setup.sh"; exit 0; }
nx() { kubectl -n "$NS" exec "$HELPER" -- chroot /host sh -c "$1"; }
nxo() { nx "$1" 2>/dev/null | tr -d '\r'; }

CONF=/etc/sysctl.d/99-cks-hardening.conf
SYSCTLS="net.ipv4.conf.all.accept_redirects=0
net.ipv4.conf.default.accept_redirects=0
net.ipv4.conf.all.send_redirects=0
net.ipv4.conf.all.log_martians=1
kernel.kptr_restrict=2
fs.suid_dumpable=0"
nx true >/dev/null 2>&1 || { echo "[SKIP] không exec được vào node-helper"; exit 0; }

not_loaded()  { local o; o=$(nxo 'cat /proc/modules') && [ -n "$o" ] && ! echo "$o" | grep -q "^$1 "; }
# sctp đang bị các network namespace giữ (refcount > 0) thì không gỡ được nếu không reboot
unused()      { not_loaded sctp || nxo 'cat /proc/modules' | awk '$1=="sctp" && $3>0 {f=1} END {exit !f}'; }
blacklisted() { nx "grep -Ehq '^[[:space:]]*blacklist[[:space:]]+$1([[:space:]]|\$)' /etc/modprobe.d/*.conf"; }
# cấu hình hiệu lực mà modprobe dùng khi ai đó load theo tên
load_blocked() { nxo "modprobe -c" | grep -Eq "^install $1 (/usr)?/bin/(false|true)"; }
runtime_is() { [ "$(nxo "sysctl -n $1")" = "$2" ]; }
persisted()  { nxo "cat $CONF" | tr -d ' \t' | grep -v '^[#;]' | grep -F "$1=" | tail -1 | grep -qx "$1=$2"; }
ipfwd_ok()   { [ "$(nxo 'sysctl -n net.ipv4.ip_forward')" = 1 ] && [ "$(nxo 'sysctl -n net.bridge.bridge-nf-call-iptables')" = 1 ]; }
node_ready() { [ "$(kubectl get node "$NODE" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')" = True ]; }

for m in sctp dccp; do
  if [ $m = sctp ]; then chk "module sctp không load (hoặc đang bị kernel giữ, hết sau reboot)" unused
  else chk "module $m không còn được load" not_loaded $m; fi
  chk "module $m có dòng blacklist trong /etc/modprobe.d/" blacklisted $m
  chk "modprobe $m bị vô hiệu (install ... /bin/false)" load_blocked $m
done
for kv in $SYSCTLS; do
  k=${kv%=*}; v=${kv#*=}
  chk "runtime $k=$v" runtime_is $k $v
  chk "persist $k=$v trong $CONF" persisted $k $v
done
chk "ip_forward và bridge-nf-call-iptables vẫn = 1" ipfwd_ok
chk "Node vẫn Ready" node_ready
finish
