# CKS Cheat Sheet — Tra nhanh 1 trang

Giả định bạn đã có CKA (kubectl/kubeadm/etcd nền tảng). Trang này chỉ gom những gì CKS cần. Chi tiết xem [README.md](../README.md), mẫu YAML xem [skeletons/](../skeletons/).

**Nhảy tới:** [Setup](#setup-60-giây-đầu) | [Context](#context-mỗi-câu) | [Sinh YAML](#sinh-yaml-nhanh) | [NetworkPolicy](#networkpolicy) | [RBAC/SA](#rbac--serviceaccount) | [apiserver/kubelet](#sửa-apiserver--kubelet) | [AppArmor/seccomp](#apparmor--seccomp) | [SecurityContext/PSA](#securitycontext--psa) | [Gatekeeper/VAP](#gatekeeper--validatingadmissionpolicy) | [Trivy & supply chain](#trivy--supply-chain) | [Falco](#falco) | [Audit](#audit-log) | [Encryption](#encryption-at-rest) | [RuntimeClass](#runtimeclass-gvisor) | [Linux](#linux-cơ-bản) | [Debug](#debug-khi-apiserverkubelet-chết)

---

## Setup (60 giây đầu)

```bash
alias k=kubectl
export do='--dry-run=client -o yaml'
export now='--force --grace-period=0'
source <(kubectl completion bash); complete -o default -F __start_kubectl k
# ~/.vimrc:  set expandtab tabstop=2 shiftwidth=2 number autoindent
```

## Context (mỗi câu)

```bash
k config get-contexts
k config use-context <name>      # LÀM TRƯỚC khi đọc tiếp đề
k config current-context
ssh <node>  ...  exit            # nhớ exit về lại trước câu sau
```

## Sinh YAML nhanh

```bash
k run p --image=nginx:1.27 $do > p.yaml
k create deploy d --image=nginx:1.27 $do > d.yaml
k create role r --verb=get,list --resource=pods -n ns
k create rolebinding rb --role=r --serviceaccount=ns:sa -n ns
k create clusterrole cr --verb=get --resource=nodes
k create secret generic s --from-literal=k=v
k create secret tls t --cert=tls.crt --key=tls.key
k create sa x -n ns
k explain pod.spec.securityContext --recursive | less
```

---

## NetworkPolicy

```yaml
# default-deny: podSelector: {} + policyTypes: [Ingress, Egress]
# allow DNS khi có egress:
egress:
- to: [{namespaceSelector: {}}]
  ports: [{protocol: UDP, port: 53}, {protocol: TCP, port: 53}]
# chặn metadata:
- to: [{ipBlock: {cidr: 0.0.0.0/0, except: [169.254.169.254/32]}}]
```
- 1 item chứa `namespaceSelector` + `podSelector` = **AND**; hai item riêng (2 dấu `-`) = **OR**.
- Có `egress:` mà thiếu `Egress` trong `policyTypes` → rule không có tác dụng.
- Flannel không enforce NetworkPolicy. Test: `k exec <pod> -- curl -m3 <svc>:<port>`.

## RBAC / ServiceAccount

```bash
k auth can-i create pods/exec --as=jane -n prod       # phải "no"
k auth can-i --list --as=system:serviceaccount:ns:sa -n ns
k get clusterrolebinding -o wide | grep -E 'cluster-admin'   # tìm binding thừa
k get role,rolebinding,clusterrole,clusterrolebinding -A | grep <sa>
k patch sa x -n ns -p '{"automountServiceAccountToken":false}'   # rồi rollout restart pod
```
Tránh wildcard `*`; dùng `resourceNames`; subresource khai riêng (`pods/log`, `pods/exec`).

---

## Sửa apiserver / kubelet

```bash
# luôn backup trước
cp /etc/kubernetes/manifests/kube-apiserver.yaml /root/kube-apiserver.yaml.bak
vi /etc/kubernetes/manifests/kube-apiserver.yaml     # kubelet tự restart static pod
watch crictl ps | grep apiserver                      # đợi lên lại
crictl logs $(crictl ps -a --name kube-apiserver -q | head -1)   # nếu crash
```
Flag hay ra: `--anonymous-auth=false` (cẩn thận probe /livez), `--authorization-mode=Node,RBAC`, `--profiling=false`, `--enable-admission-plugins=NodeRestriction,...`, `--tls-min-version=VersionTLS12`, `--audit-*`, `--encryption-provider-config`, `--admission-control-config-file`.
Thêm file/thư mục mới ⇒ phải thêm **volume + volumeMount** (hostPath) vào manifest.

```yaml
# /var/lib/kubelet/config.yaml
authentication: {anonymous: {enabled: false}}
authorization: {mode: Webhook}
readOnlyPort: 0
```
```bash
systemctl daemon-reload && systemctl restart kubelet; journalctl -u kubelet -f
kube-bench run --targets master --check 1.2.1      # đọc remediation của [FAIL]
```

---

## AppArmor / seccomp

```bash
# AppArmor: profile nằm trên NODE chạy pod
apparmor_parser -q /etc/apparmor.d/<file>; aa-status | grep <profile>
# pod: securityContext.appArmorProfile: {type: Localhost, localhostProfile: <profile>}
#  (cũ) annotation container.apparmor.security.beta.kubernetes.io/<ctr>: localhost/<profile>
k exec <pod> -- touch /tmp/x                        # Permission denied

# seccomp: /var/lib/kubelet/seccomp/profiles/<name>.json trên node
# pod: seccompProfile: {type: Localhost, localhostProfile: profiles/<name>.json}   | RuntimeDefault
k exec <pod> -- grep Seccomp /proc/1/status         # 2 = đang filter
```
Sai tên profile / thiếu dấu `,` / file không ở đúng node ⇒ pod `Blocked`/`CreateContainerError`. `k describe pod` xem lý do.

## SecurityContext / PSA

```yaml
securityContext:               # container
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true   # kèm emptyDir cho /tmp
  runAsNonRoot: true
  runAsUser: 10001
  capabilities: {drop: ["ALL"]}
# pod-level: seccompProfile: {type: RuntimeDefault}
```
```bash
k label ns myns pod-security.kubernetes.io/enforce=restricted --overwrite
k label ns myns pod-security.kubernetes.io/warn=restricted pod-security.kubernetes.io/audit=restricted
k apply -f x.yaml --dry-run=server     # xem có bị từ chối không
k -n myns get rs                       # Deployment vi phạm: lỗi nằm ở ReplicaSet events, pod không được tạo
```
PSA không kill pod đang chạy, chỉ chặn pod mới.

## Gatekeeper / ValidatingAdmissionPolicy

```bash
k get constrainttemplates; k get <kind>      # kind = spec.crd.spec.names.kind
k describe <kind> <name>                      # Status > Violations (dryrun)
k get validatingadmissionpolicy,validatingadmissionpolicybinding
```
ConstraintTemplate (Rego, `violation[{"msg": msg}]`) + Constraint (`match`, `parameters`, `enforcementAction: deny|dryrun`). VAP dùng CEL: `object.spec.template.spec.containers.all(c, !c.image.endsWith(':latest'))`. Đợi vài giây cho template sync rồi mới tạo constraint.

---

## Trivy & supply chain

```bash
trivy image --severity HIGH,CRITICAL --ignore-unfixed <img>
trivy image -f json -o out.json <img>          # hoặc --format cyclonedx / spdx-json
trivy image --exit-code 1 --severity CRITICAL <img>
trivy fs . ; trivy config .
syft <img> -o table | grep <pkg>
cosign generate-key-pair
cosign sign --key cosign.key <img>   |  cosign verify --key cosign.pub <img>
cosign sign-blob --key cosign.key f --output-signature f.sig ; cosign verify-blob --key cosign.pub --signature f.sig f
kubesec scan pod.yaml ; hadolint Dockerfile ; conftest test x.yaml -p policy/
echo "$(cat k.sha256)  k" | sha256sum --check        # verify binary
k get pods -A -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[*].image}{"\n"}{end}'
```
ImagePolicyWebhook: `--enable-admission-plugins=...,ImagePolicyWebhook`, `--admission-control-config-file`, `defaultAllow: false`, mount `/etc/kubernetes/admission`.
Dockerfile: multi-stage, pin tag/digest, `USER` non-root, không `ENV`/`ARG` secret, không `ADD <url>`.

---

## Falco

```bash
falco --validate /etc/falco/falco_rules.local.yaml
falco -r /etc/falco/falco_rules.local.yaml
journalctl -fu falco   |   k logs -n falco -l app=falco -f
systemctl restart falco        # sau khi sửa rule (nếu chạy service)
```
Rule: `rule / desc / condition / output / priority`; `macro` = condition tái dùng; `list` = tập giá trị.
Field: `proc.name proc.cmdline proc.pname evt.type evt.dir fd.name container.id container.name container.image.repository k8s.pod.name k8s.ns.name user.name`.
Điều kiện chuẩn: `spawned_process and container and proc.name in (shell_binaries)` (`evt.type in (execve, execveat) and evt.dir = <`).
Sửa rule có sẵn: chỉ thêm phần thiếu, không viết lại. Ánh xạ alert → pod: `crictl ps` / `k get pod -A -o wide` theo container id/name.

## Audit log

```yaml
apiVersion: audit.k8s.io/v1
kind: Policy
omitStages: ["RequestReceived"]
rules:                      # khớp từ trên xuống, dừng ở rule đầu tiên
- level: None   ...
- level: Metadata  resources: [{group: "", resources: ["secrets","configmaps"]}]
- level: RequestResponse ...
- level: Metadata           # catch-all CUỐI
```
```
--audit-policy-file=/etc/kubernetes/audit-policy.yaml
--audit-log-path=/var/log/kubernetes/audit/audit.log
--audit-log-maxage=7 --audit-log-maxbackup=3 --audit-log-maxsize=100
```
+ hostPath volume/volumeMount cho file policy và thư mục log. Đọc: `jq 'select(.verb=="delete")' audit.log`.

## Encryption at rest

```bash
head -c 32 /dev/urandom | base64        # key
# --encryption-provider-config=/etc/kubernetes/enc/enc.yaml  + volume
ETCDCTL_API=3 etcdctl get /registry/secrets/<ns>/<name> \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt --cert=/etc/kubernetes/pki/etcd/server.crt --key=/etc/kubernetes/pki/etcd/server.key | hexdump -C | head
# thấy k8s:enc:aescbc:v1:key1 là OK
k get secrets -A -o json | k replace -f -      # ghi lại secret cũ
```
Thứ tự provider: `aescbc` trước, `identity: {}` sau cùng. Đặt `identity` đầu ⇒ không mã hoá.

## RuntimeClass (gVisor)

```bash
k get runtimeclass; k describe runtimeclass gvisor
# handler: runsc (immutable: sai thì xoá tạo lại);  pod: spec.runtimeClassName: gvisor
k exec <pod> -- dmesg | head
```

---

## Linux cơ bản

```bash
find / -perm -4000 -type f 2>/dev/null ; chmod u-s <file>      # SUID
chmod 600 /etc/kubernetes/pki/*.key ; chown root:root <f>
ss -tulpn ; systemctl list-units --type=service --state=running
systemctl disable --now <svc> ; systemctl mask <svc>
passwd -l user ; usermod -s /usr/sbin/nologin user ; userdel -r user
iptables -L -n -v
```

## Debug khi apiserver/kubelet chết

```bash
crictl ps -a | grep -E 'apiserver|etcd'
crictl logs <id>
journalctl -u kubelet --since "5 min ago" | tail -50
ls /etc/kubernetes/manifests/ ; diff <manifest> <manifest>.bak
```
Sửa sai flag là nguyên nhân số 1: so lại với bản backup, kiểm tra đường dẫn volume/mount trùng nhau, YAML thụt dòng.

## Mẹo thời gian

- Câu dễ trước (RBAC, NetworkPolicy, SecurityContext, PSA); Falco/audit/encryption để cuối và flag.
- Mỗi câu ≤ 12–15 phút; luôn **verify bằng hành vi** (`curl`, `can-i`, `touch`, `etcdctl get`, đọc log).
- `kubectl explain`, `--help` và docs cho phép (kubernetes.io, falco.org, trivy docs, github.com/falcosecurity…) là thứ nhanh nhất khi quên cú pháp.
