#!/usr/bin/env bash
# Bài 6-02 verify
set -u
NS=cks-602
M=/etc/kubernetes/manifests/kube-apiserver.yaml
P=/etc/kubernetes/audit/audit-policy.yaml
LOG=/var/log/kubernetes/audit/audit.log
PASS=0; TOTAL=0
chk(){ TOTAL=$((TOTAL+1)); if [ "$2" = "0" ]; then echo "[PASS] $1"; PASS=$((PASS+1)); else echo "[FAIL] $1"; fi; }
K="kubectl --request-timeout=20s"

if [ ! -f "$M" ]; then echo "[SKIP] Không thấy $M, hãy chạy trên control-plane."; exit 0; fi

grep -q 'apiVersion: audit.k8s.io/v1' "$P" 2>/dev/null && grep -q 'kind: Policy' "$P" 2>/dev/null; chk "Policy $P tồn tại (audit.k8s.io/v1, kind Policy)" $?
grep -qE -- '--audit-policy-file=/etc/kubernetes/audit/audit-policy.yaml' "$M"; chk "flag --audit-policy-file đúng" $?
grep -qE -- "--audit-log-path=$LOG" "$M"; chk "flag --audit-log-path đúng" $?
( grep -q -- '--audit-log-maxage=7' "$M" && grep -q -- '--audit-log-maxbackup=3' "$M" && grep -q -- '--audit-log-maxsize=50' "$M" ); chk "rotation: maxage=7, maxbackup=3, maxsize=50" $?
( grep -qE 'mountPath:[[:space:]]*/etc/kubernetes/audit(/audit-policy.yaml)?[[:space:]]*$' "$M" && grep -qE 'mountPath:[[:space:]]*/var/log/kubernetes/audit(/audit.log)?[[:space:]]*$' "$M" ); chk "volumeMounts cho policy và thư mục log" $?

READY=1
for i in $(seq 1 30); do $K get --raw /readyz >/dev/null 2>&1 && READY=0 && break; sleep 5; done
chk "kube-apiserver Ready" $READY

if [ "$READY" != 0 ] || [ ! -f "$LOG" ]; then
  for d in "secrets chỉ log Metadata (không body)" "configmaps ghi = RequestResponse, đọc = Metadata" "deployments = Request (có requestObject, không responseObject)" "không log /healthz /readyz /livez" "request còn lại = Metadata (catch-all) và không có stage RequestReceived"; do
    chk "$d" 1
  done
  echo "SCORE $PASS/$TOTAL"; exit 1
fi

START=$(wc -l < "$LOG")
$K -n $NS delete secret verify-sec cm verify-cm deploy verify-dep --ignore-not-found >/dev/null 2>&1
START=$(wc -l < "$LOG")
$K -n $NS create secret generic verify-sec --from-literal=pw=TOPSECRETVALUE42 >/dev/null 2>&1
$K -n $NS label secret verify-sec t=1 --overwrite >/dev/null 2>&1
$K -n $NS get secret verify-sec -o name >/dev/null 2>&1
$K -n $NS create configmap verify-cm --from-literal=a=b >/dev/null 2>&1
$K -n $NS label configmap verify-cm t=1 --overwrite >/dev/null 2>&1
$K -n $NS get configmap verify-cm -o name >/dev/null 2>&1
$K -n $NS create deployment verify-dep --image=nginx:1.25-alpine --replicas=0 >/dev/null 2>&1
$K -n $NS label deployment verify-dep t=1 --overwrite >/dev/null 2>&1
$K get ns $NS -o name >/dev/null 2>&1
sleep 6
NEW=$(tail -n +$((START+1)) "$LOG")

# secrets
S=$(printf '%s\n' "$NEW" | grep -F '/secrets/verify-sec')
[ -n "$S" ] && ! printf '%s\n' "$S" | grep -qE 'requestObject|responseObject|TOPSECRETVALUE42|VE9QU0VDUkVUVkFMVUU0Mg' \
  && printf '%s\n' "$S" | grep -qF '"level":"Metadata"'
chk "secrets chỉ log Metadata (không body)" $?

# configmaps: patch = RequestResponse, get = Metadata
CP=$(printf '%s\n' "$NEW" | grep -F '/configmaps/verify-cm' | grep -F '"verb":"patch"')
CG=$(printf '%s\n' "$NEW" | grep -F '/configmaps/verify-cm' | grep -F '"verb":"get"')
[ -n "$CP" ] && printf '%s\n' "$CP" | grep -qF '"level":"RequestResponse"' && printf '%s\n' "$CP" | grep -q 'responseObject' \
  && [ -n "$CG" ] && printf '%s\n' "$CG" | grep -qF '"level":"Metadata"' && ! printf '%s\n' "$CG" | grep -q 'responseObject'
chk "configmaps ghi = RequestResponse, đọc = Metadata" $?

# deployments
D=$(printf '%s\n' "$NEW" | grep -F '/deployments/verify-dep' | grep -F '"verb":"patch"')
[ -n "$D" ] && printf '%s\n' "$D" | grep -qF '"level":"Request"' && printf '%s\n' "$D" | grep -q 'requestObject' && ! printf '%s\n' "$D" | grep -q 'responseObject'
chk "deployments = Request (có requestObject, không responseObject)" $?

# health endpoints
[ -n "$NEW" ] && ! printf '%s\n' "$NEW" | grep -qE '"requestURI":"/(healthz|readyz|livez)'
chk "không log /healthz /readyz /livez" $?

# catch-all + omitStages
N=$(printf '%s\n' "$NEW" | grep -F '"requestURI":"/api/v1/namespaces/cks-602"')
[ -n "$N" ] && printf '%s\n' "$N" | grep -qF '"level":"Metadata"' && ! printf '%s\n' "$NEW" | grep -qF '"stage":"RequestReceived"'
chk "request còn lại = Metadata (catch-all) và không có stage RequestReceived" $?

$K -n $NS delete secret verify-sec cm verify-cm deploy verify-dep --ignore-not-found >/dev/null 2>&1

echo "SCORE $PASS/$TOTAL"
[ "$PASS" -eq "$TOTAL" ]
