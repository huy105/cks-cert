#!/usr/bin/env bash
set -u
NS=cks-303
PASS=0; TOTAL=0
chk() { local d="$1"; shift; TOTAL=$((TOTAL+1)); if "$@" >/dev/null 2>&1; then PASS=$((PASS+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }
finish() { echo "SCORE $PASS/$TOTAL"; [ "$PASS" -eq "$TOTAL" ]; exit $?; }

command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }
kubectl -n "$NS" get deploy api >/dev/null 2>&1 || { echo "[FAIL] không thấy deployment api (chạy setup.sh?)"; echo "SCORE 0/1"; exit 1; }

# jsonpath container app (cấp container, fallback cấp pod cho một số field)
cj() { kubectl -n "$NS" get deploy api -o jsonpath="{.spec.template.spec.containers[?(@.name==\"app\")]$1}"; }
pj() { kubectl -n "$NS" get deploy api -o jsonpath="{.spec.template.spec$1}"; }

rollout_ok() { kubectl -n "$NS" rollout status deploy/api --timeout=120s && [ "$(kubectl -n "$NS" get deploy api -o jsonpath='{.status.readyReplicas}')" = 2 ]; }
not_priv() { [ "$(cj .securityContext.privileged)" != true ] && ! cj .securityContext.capabilities.add | grep -q .; }
drop_all() { cj .securityContext.capabilities.drop | grep -q ALL; }
no_escal() { [ "$(cj .securityContext.allowPrivilegeEscalation)" = false ]; }
nonroot_spec() {
  local nr uid
  nr=$(cj .securityContext.runAsNonRoot); [ -z "$nr" ] && nr=$(pj .securityContext.runAsNonRoot)
  uid=$(cj .securityContext.runAsUser); [ -z "$uid" ] && uid=$(pj .securityContext.runAsUser)
  [ "$nr" = true ] && [ "$uid" = 10001 ]
}
ro_spec() { [ "$(cj .securityContext.readOnlyRootFilesystem)" = true ]; }
seccomp_spec() {
  local t; t=$(cj .securityContext.seccompProfile.type); [ -z "$t" ] && t=$(pj .securityContext.seccompProfile.type)
  [ "$t" = RuntimeDefault ]
}
live_pods() { kubectl -n "$NS" get pods -l app=api -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.metadata.deletionTimestamp}{"\n"}{end}' | awk 'NF==1{print $1}'; }
each_pod() { # each_pod <cmd...>: lệnh chạy trong container, in stdout; trả về danh sách
  local p n=0
  for p in $(live_pods); do n=$((n+1)); kubectl -n "$NS" exec "$p" -c app -- sh -c "$1" 2>&1 || return 1; done
  [ "$n" -ge 2 ]
}
uid_ok()   { local o; o=$(each_pod 'id -u') || return 1; [ "$(echo "$o" | sort -u)" = 10001 ]; }
ro_beh()   { local p; for p in $(live_pods); do kubectl -n "$NS" exec "$p" -c app -- sh -c 'touch /etc/x 2>&1' | grep -qi 'read-only' || return 1; done; return 0; }
tmp_ok()   { local p; for p in $(live_pods); do kubectl -n "$NS" exec "$p" -c app -- sh -c 'touch /tmp/ok' || return 1; done; return 0; }
caps_none(){ local o; o=$(each_pod "grep '^CapEff:' /proc/1/status | awk '{print \$2}'") || return 1; [ "$(echo "$o" | sort -u)" = 0000000000000000 ]; }
nnp()      { local o; o=$(each_pod "grep '^NoNewPrivs:' /proc/1/status | awk '{print \$2}'") || return 1; [ "$(echo "$o" | sort -u)" = 1 ]; }
seccomp_b(){ local o; o=$(each_pod "grep '^Seccomp:' /proc/1/status | awk '{print \$2}'") || return 1; [ "$(echo "$o" | sort -u)" = 2 ]; }
serves()   { local o; o=$(each_pod 'wget -qO- -T 3 http://localhost:8080') || return 1; [ "$(echo "$o" | sort -u)" = ok ]; }

chk "Deployment api rollout xong, 2/2 replica ready" rollout_ok
chk "Không privileged, không còn capabilities.add" not_priv
chk "capabilities.drop chứa ALL" drop_all
chk "allowPrivilegeEscalation: false" no_escal
chk "runAsNonRoot: true và runAsUser: 10001" nonroot_spec
chk "readOnlyRootFilesystem: true" ro_spec
chk "seccompProfile RuntimeDefault" seccomp_spec
chk "Hành vi: pod chạy UID 10001" uid_ok
chk "Hành vi: ghi rootfs bị Read-only file system" ro_beh
chk "Hành vi: ghi /tmp vẫn được (emptyDir)" tmp_ok
chk "Hành vi: CapEff = 0000000000000000" caps_none
chk "Hành vi: NoNewPrivs = 1" nnp
chk "Hành vi: Seccomp = 2" seccomp_b
chk "Hành vi: http://localhost:8080 trả ok trên mọi pod" serves
finish
