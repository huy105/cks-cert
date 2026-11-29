# Quy ước viết bài tập CKS

Cấu trúc: `exercises/cks/<D>-<domain-slug>/<NN>-<slug>/` với 4 file:

| File | Nội dung |
|---|---|
| `README.md` | Đề bài kiểu thi thật (tiếng Việt, giữ thuật ngữ kỹ thuật tiếng Anh). KHÔNG chứa đáp án ở phần đầu. |
| `setup.sh` | Dựng sẵn tài nguyên đề (namespace, pod/deploy lỗi, file mẫu...) trên cluster đã có. Idempotent (chạy lại được). |
| `verify.sh` | Chấm theo hành vi thật; in `[PASS]`/`[FAIL]` từng tiêu chí, cuối cùng `SCORE x/y`, exit 0 nếu đạt hết. |
| `cleanup.sh` | Xoá mọi thứ setup tạo ra + hoàn tác thay đổi cấp node/apiserver nếu có. |

## README.md — mẫu
```
# Bài D-NN: <tên>
**Domain:** ... | **Độ khó:** Easy/Medium/Hard | **Thời gian:** N phút | **Chạm mục README:** 3.1
**Context/Node:** (ghi rõ, vd: dùng context hiện tại, namespace `xxx`)

## Đề bài
(task như đề thi: nêu rõ tên resource, namespace, đường dẫn file, giá trị cần đạt)

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup D-NN

## Verify
`bash verify.sh`

## Gợi ý
- (1-3 gợi ý ngắn, link doc ✅ được phép mở khi thi)

<details><summary>Đáp án</summary>
(lệnh/YAML đầy đủ, giải thích bẫy hay gặp)
</details>
```

## Quy tắc kỹ thuật
- Namespace riêng cho mỗi bài: `cks-<D><NN>` (vd `cks-103`); cleanup xoá namespace đó.
- Giả định: `kubectl` đã trỏ đúng cluster, quyền admin, có thể là kubeadm cluster 1 control-plane (+ worker). Script **không** được giả định cài sẵn tool nào ngoài `kubectl`, bash, coreutils, `jq` (nếu dùng jq phải kiểm tra `command -v` và fallback jsonpath).
- Bài cần thao tác trên node (apiserver manifest, kubelet config, AppArmor, seccomp, falco, audit...): setup/verify chạy trên control-plane (`/etc/kubernetes/...`). Nếu file/tool không tồn tại (vd chạy trên máy không phải node), in `[SKIP]` có lý do rõ ràng thay vì crash; không bao giờ làm hỏng cluster.
- Bài cần tool ngoài (trivy, falco, kube-bench, cosign, gatekeeper, istio, cilium): `setup.sh` tự kiểm tra `command -v` / CRD tồn tại, nếu thiếu thì in hướng dẫn cài 1 dòng và `exit 3` (đề ghi rõ **Yêu cầu** ở README).
- Bài sửa apiserver: setup phải **backup** manifest vào `/root/cks-backup/` trước, cleanup restore từ backup, rồi đợi apiserver lên lại. Không tự sửa apiserver trong setup trừ khi đề cần "trạng thái hỏng sẵn".
- Verify kiểm tra hành vi (vd `kubectl auth can-i`, thử tạo pod bị từ chối, curl timeout bằng pod tạm), không chỉ kiểm tra YAML tồn tại. Dùng `kubectl run ... --rm -i --restart=Never --timeout` hoặc pod tạm có tên `verify-*` và xoá sau.
- Dùng ảnh nhẹ, phổ biến: `nginx:1.25-alpine`, `busybox:1.36`, `curlimages/curl`. Không phụ thuộc registry riêng.
- Mỗi script bắt đầu `#!/usr/bin/env bash`, `set -u` (không `set -e` ở verify để chấm hết tiêu chí). Không tương tác (không `read`).
- Đa dạng: 5 bài/domain phải khác nhau về chủ đề con, mix Easy/Medium/Hard, ít nhất 1 bài "sửa cái đang hỏng" và 1 bài "viết từ đầu".
- Đáp án phải chính xác với K8s ≥ 1.30 (không dùng PSP, `appArmorProfile` field ưu tiên, nhắc annotation cũ).
