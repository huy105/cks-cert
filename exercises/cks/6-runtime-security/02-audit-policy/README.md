# Bài 6-02: Viết Audit Policy và gắn vào kube-apiserver
**Domain:** Monitoring, Logging & Runtime Security | **Độ khó:** Hard | **Thời gian:** 20 phút | **Chạm mục README:** 6.2
**Context/Node:** control-plane (sửa `/etc/kubernetes/manifests/kube-apiserver.yaml`), namespace `cks-602`.

## Đề bài
Cluster chưa bật audit logging. Hãy viết từ đầu và bật:

1. Policy tại `/etc/kubernetes/audit/audit-policy.yaml` (`audit.k8s.io/v1`, bỏ stage `RequestReceived`) với các yêu cầu, áp dụng đúng thứ tự ưu tiên hợp lý:
   - Không log (`None`): mọi request của user `system:kube-proxy`; và các nonResourceURLs `/healthz*`, `/readyz*`, `/livez*`.
   - `RequestResponse`: các thao tác ghi (`create`, `update`, `patch`, `delete`) trên `configmaps` trong namespace `cks-602`.
   - `Metadata`: mọi verb trên `secrets` và `configmaps` ở tất cả namespace (tuyệt đối không log body của secret).
   - `Request`: mọi verb trên `deployments` (group `apps`).
   - `Metadata` cho mọi request còn lại.
2. Bật trên kube-apiserver: log tại `/var/log/kubernetes/audit/audit.log`, giữ tối đa 7 ngày, 3 file backup, mỗi file tối đa 50 MB. Mount hostPath cần thiết để apiserver đọc được policy và ghi được log.
3. Apiserver phải chạy ổn định (Ready) sau khi sửa.

## Setup (agent chạy)
`bash setup.sh`   # backup manifest vào /root/cks-backup/, tạo namespace cks-602

## Verify
`bash verify.sh`  # tạo secret/configmap/deployment thử rồi đọc audit log để kiểm tra mức log thật

## Gợi ý
- Mẫu policy, flag và volume: https://kubernetes.io/docs/tasks/debug/debug-cluster/audit/
- Rule khớp theo thứ tự từ trên xuống, rule đầu tiên khớp thắng.
- Sai manifest thì apiserver không lên; restore từ `/root/cks-backup/kube-apiserver.yaml.602`.

<details><summary>Đáp án</summary>

```yaml
# /etc/kubernetes/audit/audit-policy.yaml
apiVersion: audit.k8s.io/v1
kind: Policy
omitStages: ["RequestReceived"]
rules:
- level: None
  users: ["system:kube-proxy"]
- level: None
  nonResourceURLs: ["/healthz*", "/readyz*", "/livez*"]
- level: RequestResponse            # phải đứng TRƯỚC rule Metadata chung cho configmaps
  namespaces: ["cks-602"]
  verbs: ["create", "update", "patch", "delete"]
  resources:
  - group: ""
    resources: ["configmaps"]
- level: Metadata
  resources:
  - group: ""
    resources: ["secrets", "configmaps"]
- level: Request
  resources:
  - group: "apps"
    resources: ["deployments"]
- level: Metadata
```
Trong `/etc/kubernetes/manifests/kube-apiserver.yaml`:
```yaml
    - --audit-policy-file=/etc/kubernetes/audit/audit-policy.yaml
    - --audit-log-path=/var/log/kubernetes/audit/audit.log
    - --audit-log-maxage=7
    - --audit-log-maxbackup=3
    - --audit-log-maxsize=50
...
    volumeMounts:
    - {mountPath: /etc/kubernetes/audit, name: audit, readOnly: true}
    - {mountPath: /var/log/kubernetes/audit, name: audit-log}
...
  volumes:
  - {name: audit, hostPath: {path: /etc/kubernetes/audit, type: DirectoryOrCreate}}
  - {name: audit-log, hostPath: {path: /var/log/kubernetes/audit, type: DirectoryOrCreate}}
```
Bẫy: đặt rule Metadata của configmaps lên trước thì rule RequestResponse không bao giờ được khớp; quên mount thư mục log thì apiserver crash. Theo dõi: `crictl ps -a | grep apiserver`, `tail -f /var/log/kubernetes/audit/audit.log | jq .`
</details>
