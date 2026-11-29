# Bài 6-03: Encryption at Rest cho Secret trong etcd
**Domain:** Monitoring, Logging & Runtime Security | **Độ khó:** Hard | **Thời gian:** 20 phút | **Chạm mục README:** 6.3
**Context/Node:** control-plane kubeadm (etcd stacked), namespace `cks-603`.
**Yêu cầu:** `etcdctl` cài trên control-plane. Thiếu thì `setup.sh` in hướng dẫn cài và exit 3.

## Đề bài
Namespace `cks-603` đã có 2 secret tạo từ trước (`db-pass`, `api-key`) đang lưu plaintext trong etcd.

1. Tạo `/etc/kubernetes/enc/enc.yaml` (`EncryptionConfiguration`) mã hoá resource `secrets` bằng provider `aescbc`, key tên `cks-key` dài đúng 32 byte (sinh ngẫu nhiên, base64), và `identity: {}` đặt **sau** aescbc để vẫn đọc được dữ liệu cũ.
2. Bật trên kube-apiserver (flag + hostPath volume/volumeMount cho thư mục `/etc/kubernetes/enc`), apiserver phải Ready.
3. Mã hoá lại (re-write) toàn bộ secret trong namespace `cks-603` để 2 secret cũ cũng được mã hoá trong etcd.
4. Lưu bằng chứng: output lệnh `etcdctl get /registry/secrets/cks-603/db-pass` (đã lọc bằng `strings`, không dùng hexdump -C) vào `/root/cks-603/etcd-evidence.txt`, trong đó phải thấy tiền tố `k8s:enc:aescbc:v1:cks-key`.

## Setup (agent chạy)
`bash setup.sh`   # backup manifest, tạo namespace và 2 secret plaintext

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/tasks/administer-cluster/encrypt-data/
- Đường dẫn cert cho etcdctl: `/etc/kubernetes/pki/etcd/{ca.crt,server.crt,server.key}`, endpoint `https://127.0.0.1:2379`.
- Secret tạo từ trước không tự được mã hoá, cần `kubectl replace`.

<details><summary>Đáp án</summary>

```bash
mkdir -p /etc/kubernetes/enc /root/cks-603
KEY=$(head -c 32 /dev/urandom | base64)
cat > /etc/kubernetes/enc/enc.yaml <<EOF
apiVersion: apiserver.config.k8s.io/v1
kind: EncryptionConfiguration
resources:
- resources: ["secrets"]
  providers:
  - aescbc:
      keys:
      - name: cks-key
        secret: $KEY
  - identity: {}
EOF
chmod 600 /etc/kubernetes/enc/enc.yaml
```
Sửa `/etc/kubernetes/manifests/kube-apiserver.yaml`:
```yaml
    - --encryption-provider-config=/etc/kubernetes/enc/enc.yaml
...
    volumeMounts:
    - {mountPath: /etc/kubernetes/enc, name: enc, readOnly: true}
...
  volumes:
  - {name: enc, hostPath: {path: /etc/kubernetes/enc, type: DirectoryOrCreate}}
```
Đợi apiserver lên lại rồi:
```bash
kubectl get secrets -n cks-603 -o json | kubectl replace -f -
ETCDCTL_API=3 etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key get /registry/secrets/cks-603/db-pass | strings \
  > /root/cks-603/etcd-evidence.txt
```
Bẫy: đặt `identity` trước `aescbc` thì secret mới vẫn ghi plaintext; key không đủ 32 byte thì apiserver không lên; quên mount thư mục enc thì apiserver crash. Không dùng `hexdump -C` cho bằng chứng vì tiền tố bị vỡ qua nhiều dòng.
</details>
