#!/usr/bin/env bash
# Bài 6-01 setup: rule Falco hỏng + 3 pod (1 pod spawn shell định kỳ)
set -u
NS=cks-601

if ! command -v falco >/dev/null 2>&1; then
  echo "[MISSING] Cần Falco trên node này. Cài: https://falco.org/docs/setup/packages/ (apt: thêm repo falcosecurity, 'apt-get install -y falco', chọn driver modern_ebpf)"
  exit 3
fi
command -v kubectl >/dev/null 2>&1 || { echo "[MISSING] kubectl"; exit 3; }

mkdir -p /root/cks-601 /root/cks-backup
BK=/root/cks-backup/falco_rules.local.yaml.601
if [ ! -e "$BK" ] && [ ! -e "$BK.none" ]; then
  if [ -f /etc/falco/falco_rules.local.yaml ]; then cp /etc/falco/falco_rules.local.yaml "$BK"; else touch "$BK.none"; fi
fi

cat > /root/cks-601/shell-rule.yaml <<'EOF'
- rule: Shell Spawned In Container
  desc: Detect shell spawned inside a container
  condition: >
    spawned_process and container and proc.name in (shell_names)
  output: >
    Shell spawned (user=%user.name proc=%proc.name)
  priority: INFO
  tags: [cks]
EOF
rm -f /root/cks-601/offender.txt

kubectl create ns $NS --dry-run=client -o yaml | kubectl apply -f - >/dev/null

pods=(app-a app-b app-c)
names=(nginx-web cache-worker report-job)
OFF=${pods[$((RANDOM % 3))]}
echo "$OFF" > /root/cks-backup/601-offender

for i in 0 1 2; do
  p=${pods[$i]}; c=${names[$i]}
  if [ "$p" = "$OFF" ]; then
    CMD='["sh","-c","while true; do sh -c \"echo ping\" >/dev/null; sleep 10; done"]'
  else
    CMD='["sleep","36000"]'
  fi
  kubectl delete pod "$p" -n $NS --ignore-not-found --wait=true >/dev/null 2>&1
  cat <<EOF | kubectl apply -f - >/dev/null
apiVersion: v1
kind: Pod
metadata:
  name: $p
  namespace: $NS
spec:
  containers:
  - name: $c
    image: busybox:1.36
    command: $CMD
EOF
done

echo "[OK] Đã tạo rule hỏng tại /root/cks-601/shell-rule.yaml và 3 pod trong namespace $NS."
