#!/usr/bin/env bash
set -u
NS=cks-309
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

L=/opt/cks-lab-309
J=$L/etc/docker/daemon.json
S=$L/systemd/docker.service
K=$L/systemd/docker.socket
G=$L/etc/group
nx "test -f $J && test -f $S && test -f $K && test -f $G" >/dev/null 2>&1 || { echo "[SKIP] thiếu file lab, chạy lại setup.sh"; exit 0; }

jqt() { nx "jq -e '$1' $J"; }
execstart() { nxo "grep -E '^ExecStart=.' $S"; }
json_valid()   { jqt 'type == "object"'; }
json_no_tcp()  { jqt '[.hosts // [] | .[] | select(startswith("tcp://"))] | length == 0'; }
unit_no_tcp()  { local e; e=$(execstart); [ -n "$e" ] && ! echo "$e" | grep -Eq 'tcp://|2375'; }
unit_socket()  { execstart | grep -Eq '^ExecStart=/usr/bin/dockerd .*(-H |--host[= ])(fd://|unix://)'; }
# -H trên command line + "hosts" trong daemon.json => dockerd không start
no_conflict()  { jqt 'has("hosts") | not' || ! execstart | grep -Eq ' (-H|--host)'; }
json_group()   { jqt '.group == null or .group == "root"'; }
sock_group()   { [ "$(nxo "grep -E '^SocketGroup=' $K" | tail -1)" = SocketGroup=root ]; }
sock_mode()    { nxo "grep -E '^SocketMode=' $K" | tail -1 | grep -Eqx 'SocketMode=0?6[06]0'; }
icc_off()      { jqt '.icc == false'; }
nnp_on()       { jqt '."no-new-privileges" == true'; }
logs_kept()    { jqt '."log-driver" == "json-file" and ."log-opts"."max-size" == "10m"'; }
json_perm()    { [ "$(nxo "stat -c '%a %u:%g' $J")" = "644 0:0" ]; }
members()      { nxo "grep '^docker:' $G" | cut -d: -f4 | tr ',' '\n'; }
dev_removed()  { local m; m=$(members); ! echo "$m" | grep -qx developer && nx "grep -q '^docker:x:999:' $G"; }
others_kept()  { local m; m=$(members); echo "$m" | grep -qx ci-runner && echo "$m" | grep -qx ops-admin && nx "grep -q '^developer:x:1001:' $G && grep -q '^sudo:x:27:ops-admin' $G"; }
not_installed(){ nx '! command -v dockerd'; }

chk "daemon.json là JSON hợp lệ" json_valid
chk "daemon.json không còn listener tcp://" json_no_tcp
chk "docker.service không còn tcp:// 2375" unit_no_tcp
chk "docker.service vẫn giữ socket local (-H fd:// hoặc unix://)" unit_socket
chk "Không khai báo host ở cả ExecStart lẫn daemon.json" no_conflict
chk "daemon.json: group không còn là docker (root)" json_group
chk "docker.socket: SocketGroup=root" sock_group
chk "docker.socket: SocketMode không cho other truy cập (0660/0600)" sock_mode
chk "daemon.json: icc=false" icc_off
chk "daemon.json: no-new-privileges=true" nnp_on
chk "daemon.json: giữ nguyên cấu hình log" logs_kept
chk "daemon.json mode 644, owner root:root" json_perm
chk "user developer đã bị gỡ khỏi group docker" dev_removed
chk "ci-runner, ops-admin và các group khác giữ nguyên" others_kept
chk "Không cài docker lên node" not_installed
finish
