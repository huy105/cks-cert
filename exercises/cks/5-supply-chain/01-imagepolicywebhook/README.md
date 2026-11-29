# Bài 5-01: Siết ImagePolicyWebhook (fail-closed)
**Domain:** 5 Supply Chain Security | **Độ khó:** Hard | **Thời gian:** 15 phút | **Chạm mục README:** 5.3
**Context/Node:** chạy trên **control-plane** (cần root, truy cập `/etc/kubernetes/`). Namespace `cks-501`.

**Yêu cầu:** cluster kubeadm, bạn SSH được vào control-plane node.

## Đề bài
Team security đã chuẩn bị sẵn cấu hình admission cho `ImagePolicyWebhook` tại thư mục `/etc/kubernetes/admission/`:
- `admission-config.yaml` (AdmissionConfiguration)
- `kubeconfig-for-webhook.yaml` (kubeconfig trỏ tới backend `https://127.0.0.1:1/image_policy`; backend này **hiện không chạy**)

Nhưng cấu hình đang sai/chưa được bật. Hãy:
1. Sửa `/etc/kubernetes/admission/admission-config.yaml` để plugin **fail-closed**: nếu webhook không trả lời thì **từ chối** pod (`defaultAllow: false`).
2. Bật plugin `ImagePolicyWebhook` trên `kube-apiserver` (giữ nguyên `NodeRestriction`) và trỏ `--admission-control-config-file` tới file trên.
3. Mount thư mục `/etc/kubernetes/admission` vào pod kube-apiserver (hostPath, `readOnly: true`) để apiserver đọc được file.
4. Đợi apiserver chạy lại. Tạo pod bất kỳ trong namespace `cks-501` phải bị từ chối bởi ImagePolicyWebhook.

Lưu ý: backup manifest apiserver đã được setup lưu tại `/root/cks-backup/`.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 5-01

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/reference/access-authn-authz/admission-controllers/#imagepolicywebhook
- Sai 1 dấu cách trong static pod manifest là apiserver không lên: xem `crictl ps -a` và `/var/log/pods/kube-system_kube-apiserver-*`.
- Nhớ cả `volumes` lẫn `volumeMounts`.

<details><summary>Đáp án</summary>

```bash
sudo sed -i 's/defaultAllow: true/defaultAllow: false/' /etc/kubernetes/admission/admission-config.yaml
sudo vi /etc/kubernetes/manifests/kube-apiserver.yaml
```
Trong `kube-apiserver.yaml`:
```yaml
    - --enable-admission-plugins=NodeRestriction,ImagePolicyWebhook
    - --admission-control-config-file=/etc/kubernetes/admission/admission-config.yaml
    ...
    volumeMounts:
    - {mountPath: /etc/kubernetes/admission, name: admission, readOnly: true}
  ...
  volumes:
  - hostPath: {path: /etc/kubernetes/admission, type: DirectoryOrCreate}
    name: admission
```
Đợi apiserver restart (`kubectl get --raw /readyz`). Test: `kubectl run t -n cks-501 --image=busybox:1.36` => `Forbidden: ... image policy webhook backend denied one or more images`.

Bẫy: `defaultAllow: true` làm webhook chết = cho qua hết (fail-open); thiếu volumeMount thì apiserver crash vì không đọc được config; bật plugin mà quên `--admission-control-config-file` thì plugin dùng cấu hình rỗng và apiserver lỗi.
</details>
