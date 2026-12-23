# Bài 6-07: Điều tra sự cố bằng audit log
**Domain:** Monitoring, Logging & Runtime Security | **Độ khó:** Medium | **Thời gian:** 12 phút | **Chạm mục README:** 6.3, 6.6 (Audit logs, investigation)
**Context/Node:** chạy bằng root (`sudo -i`), namespace `cks-607`. Không cần sửa kube-apiserver.

## Đề bài
Bạn được giao file audit log `/root/cks-607/audit.log` (mỗi dòng là một JSON event). Xét các tài nguyên trong namespace `cks-607`:

1. Ai đã **đọc thành công** Secret `db-credentials`? Ghi username vào `/root/cks-607/reader.txt`, source IP vào `/root/cks-607/reader-ip.txt`.
2. Ai đã **xoá thành công** Secret `api-token`? Ghi username (đầy đủ) vào `/root/cks-607/deleter.txt`, source IP vào `/root/cks-607/deleter-ip.txt`.
3. Ai đã **exec thành công** vào pod `payment-api-6f9c`? Ghi vào `/root/cks-607/exec-user.txt` và `/root/cks-607/exec-ip.txt`.
4. Identity đã xoá `api-token` là một ServiceAccount đang tồn tại trên cluster. Gỡ toàn bộ quyền của nó trên `secrets`, nhưng giữ quyền `get/list/watch pods`.

Mỗi file chỉ 1 dòng.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 6-07

## Verify
`bash verify.sh`

## Gợi ý
- `jq -c 'select(...)' audit.log`, chú ý `objectRef.resource/subresource/name/namespace` và `responseStatus.code`.
- https://kubernetes.io/docs/tasks/debug/debug-cluster/audit/

<details><summary>Đáp án</summary>

```bash
cd /root/cks-607
F='[.verb, .user.username, .sourceIPs[0], .objectRef.namespace, .responseStatus.code] | @tsv'
jq -r "select(.objectRef.resource==\"secrets\" and .objectRef.name==\"db-credentials\") | $F" audit.log
jq -r "select(.objectRef.resource==\"secrets\" and .objectRef.name==\"api-token\" and .verb==\"delete\") | $F" audit.log
jq -r "select(.objectRef.subresource==\"exec\" and .objectRef.name==\"payment-api-6f9c\") | $F" audit.log

echo dev-mallory > reader.txt;   echo 203.0.113.45 > reader-ip.txt
echo system:serviceaccount:cks-607:ci-runner > deleter.txt; echo 198.51.100.7 > deleter-ip.txt
echo dev-eve > exec-user.txt;    echo 172.16.5.99 > exec-ip.txt

kubectl -n cks-607 edit role ci-runner      # xoá rule có resources: ["secrets"]
kubectl auth can-i delete secrets -n cks-607 --as=system:serviceaccount:cks-607:ci-runner   # no
```
Không có `jq`: `grep '"name":"api-token"' audit.log | grep '"verb":"delete"'`.

Bẫy hay gặp:
- Request bị `403` không tính là đọc/xoá/exec được.
- Có Secret trùng tên ở namespace khác (`staging`).
- `exec` có thể là verb `create` (SPDY) hoặc `get` (WebSocket, kubectl >= 1.31); hãy lọc theo `subresource=="exec"`, code thành công là `101`.
- Đừng xoá cả RoleBinding vì sẽ mất luôn quyền trên pods.
</details>
