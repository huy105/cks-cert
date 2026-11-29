# CKS YAML / config skeletons

Mẫu để copy nhanh khi thi CKS. Trong phòng thi chỉ mở được docs cho phép (kubernetes.io, falco.org, trivy…), nên các file này dùng để **luyện gõ thuộc**, không phải để mở lúc thi.

Sinh bằng lệnh trước khi copy mẫu: `k run x --image=nginx $do`, `k create role/rolebinding/clusterrole/secret tls ... $do`, `k create sa x`.

| File | Domain | Nội dung |
|---|---|---|
| `networkpolicy.yaml` | 1 | default-deny, allow AND/OR, DNS egress, chặn metadata 169.254.169.254 |
| `ingress.yaml`, `configmap-secret.yaml` | 1, 4 | Ingress TLS, Secret `kubernetes.io/tls`, mount secret dạng volume |
| `service.yaml`, `pod.yaml`, `deployment.yaml` | chung | khuôn cơ bản (deployment đã hardened) |
| `rbac.yaml`, `clusterrole.yaml`, `serviceaccount.yaml` | 2 | least-privilege, `resourceNames`, `automountServiceAccountToken` |
| `apparmor-profile.txt` | 3 | profile AppArmor + lệnh load/verify |
| `seccomp-profile.json` | 3 | profile seccomp (blacklist/whitelist) |
| `securitycontext.yaml` | 3, 4 | Pod đạt PSS restricted: drop ALL, non-root, seccomp, appArmor |
| `namespace-psa.yaml` | 4 | label Pod Security Admission |
| `gatekeeper.yaml` | 4, 5 | ConstraintTemplate + Constraint (allowed repos / latest tag) |
| `validatingadmissionpolicy.yaml` | 4 | CEL thay Gatekeeper |
| `istio-peerauthentication.yaml` | 4 | mTLS STRICT |
| `imagepolicywebhook.yaml` | 5 | AdmissionConfiguration + kubeconfig webhook |
| `falco-rules.yaml` | 6 | list/macro/rule, override |
| `audit-policy.yaml` | 6 | audit Policy các mức level |
| `encryption-config.yaml` | 6 | EncryptionConfiguration aescbc + identity |
| `runtimeclass.yaml` | 6 | RuntimeClass gVisor + Pod |

Ghi chú seccomp: đặt file tại `/var/lib/kubelet/seccomp/profiles/<tên>.json` trên node chạy pod; pod dùng `seccompProfile: {type: Localhost, localhostProfile: profiles/<tên>.json}`. Whitelist = `defaultAction: SCMP_ACT_ERRNO` + liệt kê syscall `SCMP_ACT_ALLOW`; `SCMP_ACT_LOG` để debug.

Nhiều file `.yaml` chứa nhiều tài liệu (`---`) nên không `yaml.safe_load` được một lần (script `scripts/validate-exercise-structure.sh` dùng `safe_load` cho từng file skeleton, có thể báo lỗi giả với các file này).
