#!/usr/bin/env bash
# Bài 6-03 verify
set -u
NS=cks-603
M=/etc/kubernetes/manifests/kube-apiserver.yaml
C=/etc/kubernetes/enc/enc.yaml
PASS=0; TOTAL=0
chk(){ TOTAL=$((TOTAL+1)); if [ "$2" = "0" ]; then echo "[PASS] $1"; PASS=$((PASS+1)); else echo "[FAIL] $1"; fi; }
K="kubectl --request-timeout=20s"

if [ ! -f "$M" ]; then echo "[SKIP] Không thấy $M, hãy chạy trên control-plane."; exit 0; fi

etcd_get(){ ETCDCTL_API=3 etcdctl --endpoints=https://127.0.0.1:2379 --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt --key=/etc/kubernetes/pki/etcd/server.key get "$1" --print-value-only 2>/dev/null; }
encrypted(){ # $1 = secret name, $2 = plaintext
  local out; out=$(etcd_get "/registry/secrets/$NS/$1" | head -c 400 | tr -c '[:print:]' '\n')
  [ -n "$out" ] && printf '%s' "$out" | grep -q 'k8s:enc:aescbc:v1:cks-key' && ! printf '%s' "$out" | grep -q "$2"
}

( grep -q 'kind: EncryptionConfiguration' "$C" && grep -q 'secrets' "$C" && grep -q 'aescbc' "$C" && grep -qE 'name:[[:space:]]*cks-key' "$C" ) 2>/dev/null
chk "enc.yaml: EncryptionConfiguration, secrets, aescbc, key tên cks-key" $?

KEY=$(grep -m1 -E '^[[:space:]]*secret:' "$C" 2>/dev/null | awk '{print $NF}')
LEN=$(printf '%s' "$KEY" | base64 -d 2>/dev/null | wc -c)
[ "$LEN" -eq 32 ]; chk "key aescbc dài đúng 32 byte" $?

A=$(grep -n 'aescbc' "$C" 2>/dev/null | head -1 | cut -d: -f1)
I=$(grep -n 'identity' "$C" 2>/dev/null | tail -1 | cut -d: -f1)
[ -n "$A" ] && [ -n "$I" ] && [ "$I" -gt "$A" ]; chk "identity đặt sau aescbc" $?

grep -q -- '--encryption-provider-config=/etc/kubernetes/enc/enc.yaml' "$M"; chk "flag --encryption-provider-config trong apiserver manifest" $?
grep -qE 'mountPath:[[:space:]]*/etc/kubernetes/enc(/enc.yaml)?[[:space:]]*$' "$M"; chk "volumeMount cho /etc/kubernetes/enc" $?

READY=1
for i in $(seq 1 30); do $K get --raw /readyz >/dev/null 2>&1 && READY=0 && break; sleep 5; done
chk "kube-apiserver Ready" $READY

if [ "$READY" != 0 ] || ! command -v etcdctl >/dev/null 2>&1; then
  for d in "secret cũ db-pass được mã hoá trong etcd" "secret cũ api-key được mã hoá trong etcd" "secret mới ghi vào etcd ở dạng mã hoá" "kubectl vẫn đọc được db-pass đúng giá trị"; do chk "$d" 1; done
else
  encrypted db-pass plaintext-pass-123; chk "secret cũ db-pass được mã hoá trong etcd (đã re-write)" $?
  encrypted api-key plaintext-key-456; chk "secret cũ api-key được mã hoá trong etcd (đã re-write)" $?
  $K -n $NS create secret generic verify-enc --from-literal=v=verify-plain-789 >/dev/null 2>&1
  encrypted verify-enc verify-plain-789; chk "secret mới ghi vào etcd ở dạng mã hoá" $?
  $K -n $NS delete secret verify-enc --ignore-not-found >/dev/null 2>&1
  V=$($K -n $NS get secret db-pass -o jsonpath='{.data.password}' 2>/dev/null | base64 -d 2>/dev/null)
  [ "$V" = "plaintext-pass-123" ]; chk "kubectl vẫn đọc được db-pass đúng giá trị" $?
fi

grep -aq 'k8s:enc:aescbc:v1:cks-key' /root/cks-603/etcd-evidence.txt 2>/dev/null; chk "etcd-evidence.txt có tiền tố k8s:enc:aescbc:v1:cks-key" $?

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
