# Bài 2-05: Lập kế hoạch nâng cấp kubeadm (chỉ mô phỏng)
**Domain:** Cluster Hardening | **Độ khó:** Easy | **Thời gian:** 8 phút | **Chạm mục README:** 2.5
**Context/Node:** chạy trên node **control-plane** kubeadm (quyền root). Thư mục làm việc `/tmp/cks-205`

## Đề bài
Bạn được yêu cầu chuẩn bị nâng cấp cụm để vá lỗ hổng. **Không được nâng cấp thật** (không `apt-get install`, không `kubeadm upgrade apply`, không drain/cordon node). Hoàn thành file `/tmp/cks-205/answers.env` (setup đã tạo mẫu) và `/tmp/cks-205/plan.txt`:

1. Chạy `kubeadm upgrade plan` và lưu toàn bộ output vào `/tmp/cks-205/plan.txt`.
2. Điền vào `answers.env`:
   - `CP_VERSION`: version server Kubernetes hiện tại của control-plane (vd `v1.31.1`).
   - `KUBEADM_VERSION`: version binary `kubeadm` đang cài.
   - `NODE_COUNT`: số node trong cụm.
   - `TARGET_VERSION`: version đích mà `kubeadm upgrade plan` đề xuất (phải xuất hiện trong `plan.txt`); nếu cụm đã mới nhất thì ghi `none`.
   - `SKIP_MINOR`: kubeadm có cho nâng nhảy qua một minor version (vd 1.29 -> 1.31) không? (`yes`/`no`)
   - `CP_ORDER`: thứ tự đúng các bước nâng **control-plane**, dùng mã bước ở `/tmp/cks-205/steps.txt`, ngăn cách bằng dấu phẩy.
   - `WORKER_ORDER`: thứ tự đúng các bước nâng **worker node** (các bước chạy trên worker hoặc lệnh drain từ control-plane), cùng định dạng.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 2-05

**Yêu cầu:** `kubeadm` đã cài (nếu thiếu, setup thoát với mã 3).

## Verify
`bash verify.sh`

## Gợi ý
- `kubeadm version -o short`, `kubectl get nodes -o wide`
- https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/
- https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/upgrading-linux-nodes/

<details><summary>Đáp án</summary>

```bash
kubeadm upgrade plan | tee /tmp/cks-205/plan.txt
kubeadm version -o short
kubectl version | grep Server
kubectl get nodes --no-headers | wc -l
```
```
SKIP_MINOR=no
CP_ORDER=B,C,D,A,E,F,G
WORKER_ORDER=B,H,A,E,F,G
```
- Control-plane: nâng `kubeadm` (B) -> `kubeadm upgrade plan` (C) -> `kubeadm upgrade apply` (D) -> drain (A) -> nâng `kubelet`/`kubectl` (E) -> daemon-reload + restart kubelet (F) -> uncordon (G).
- Worker: nâng `kubeadm` (B) -> `kubeadm upgrade node` (H) -> drain từ control-plane (A) -> nâng kubelet/kubectl (E) -> restart kubelet (F) -> uncordon (G). Worker dùng `upgrade node`, không dùng `apply`.
- Version skew: chỉ được nâng từng minor một; kubelet không được mới hơn kube-apiserver.
</details>
