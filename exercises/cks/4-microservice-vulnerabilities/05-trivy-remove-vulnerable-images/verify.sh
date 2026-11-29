#!/usr/bin/env bash
set -u
NS=cks-405
if ! command -v trivy >/dev/null 2>&1; then
  echo "[SKIP] Không có trivy, không chấm được."
  exit 3
fi

declare -A IMG=(
  [web-old]=nginx:1.19
  [cache-old]=redis:5.0
  [tools]=busybox:1.36
  [web-new]=nginx:1.27-alpine
  [legacy-os]=alpine:3.10
)

# Tính tập kỳ vọng bằng cách tự quét lại (kết quả theo DB hiện tại)
expected=""
for n in web-old cache-old tools web-new legacy-os; do
  if ! out=$(trivy image -q --severity CRITICAL --scanners vuln --format json "${IMG[$n]}" 2>/dev/null) || [ -z "$out" ]; then
    echo "[SKIP] Trivy quét ${IMG[$n]} thất bại (DB/mạng?), không chấm được."
    exit 3
  fi
  c=$(printf '%s\n' "$out" | grep -c '"Severity": "CRITICAL"')
  [ "$c" -gt 0 ] && expected="$expected$n"$'\n'
done
expected=$(printf '%s' "$expected" | sed '/^$/d' | sort)

pass=0; total=0
check() { local d="$1"; shift; total=$((total+1)); if "$@" >/dev/null 2>&1; then pass=$((pass+1)); echo "[PASS] $d"; else echo "[FAIL] $d"; fi; }

file_ok() {
  [ -f /tmp/cks-405/critical.txt ] || return 1
  got=$(sed 's/[[:space:]]//g; /^$/d' /tmp/cks-405/critical.txt | sort)
  [ "$got" = "$expected" ]
}
deleted_ok() {
  for n in $expected; do
    kubectl -n "$NS" get deploy "$n" >/dev/null 2>&1 && return 1
  done
  return 0
}
kept_ok() {
  for n in web-old cache-old tools web-new legacy-os; do
    echo "$expected" | grep -qx "$n" && continue
    kubectl -n "$NS" get deploy "$n" >/dev/null 2>&1 || return 1
  done
  return 0
}
report_ok() {
  f=/tmp/cks-405/nginx-1.19.txt
  [ -s "$f" ] && grep -q "nginx:1.19" "$f" && ! grep -qw "LOW\|MEDIUM" "$f"
}

echo "(Kỳ vọng theo Trivy hiện tại - deployment có CRITICAL: $(echo $expected))"
check "critical.txt liệt kê đúng deployment có CRITICAL" file_ok
check "Các deployment có CRITICAL đã bị xoá" deleted_ok
check "Deployment không có CRITICAL vẫn còn nguyên" kept_ok
check "Báo cáo nginx:1.19 chỉ HIGH,CRITICAL lưu đúng file" report_ok

echo "SCORE $pass/$total"
[ "$pass" -eq "$total" ]
