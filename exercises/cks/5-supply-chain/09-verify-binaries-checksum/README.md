# Bài 5-09: Verify checksum binary, xoá file bị sửa đổi
**Domain:** 5 Supply Chain Security | **Độ khó:** Easy | **Thời gian:** 5 phút | **Chạm mục README:** 5.0
**Context/Node:** máy đang làm bài, thư mục `/tmp/cks-509/`.

## Đề bài
Thư mục `/tmp/cks-509/bin/` chứa các binary Kubernetes (giả lập) vừa tải về. File `/tmp/cks-509/SHA512SUMS` là checksum chính thức của nhà phát hành.

1. Kiểm tra checksum của tất cả binary.
2. **Xoá** những binary không khớp checksum. Giữ nguyên các binary hợp lệ và không sửa `SHA512SUMS`.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 5-09

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/ (phần validate binary)
- `sha512sum --check` đọc file dạng `<hash>  <tên file>`.

<details><summary>Đáp án</summary>

```bash
cd /tmp/cks-509/bin
sha512sum -c ../SHA512SUMS
sha512sum -c ../SHA512SUMS 2>/dev/null | awk -F': ' '$2=="FAILED"{print $1}' | xargs -r rm --
```

**Với binary Kubernetes thật** (mỗi file trên dl.k8s.io đều có `.sha512` / `.sha256` đi kèm):
```bash
VER=$(kubectl version -o json | jq -r .serverVersion.gitVersion)   # vd v1.33.x
curl -sL https://dl.k8s.io/release/$VER/bin/linux/amd64/kubelet.sha512
sha512sum "$(command -v kubelet)"                                  # hai hash phải trùng
# hoặc
echo "$(curl -sL https://dl.k8s.io/release/$VER/bin/linux/amd64/kubectl.sha512)  $(command -v kubectl)" | sha512sum --check
```
Control-plane chạy dạng container: so với binary trong image/tarball `kubernetes-server-linux-amd64.tar.gz`, ví dụ lấy file trong container qua `/proc/<pid>/root/usr/local/bin/kube-apiserver` rồi `sha512sum`.

Bẫy: so sánh bằng mắt vài ký tự đầu/cuối (dùng `sha512sum -c` hoặc `grep <hash>`); version tải checksum phải trùng version binary; hash đúng nhưng tên file khác vẫn phải đối chiếu đúng dòng.
</details>
