# Bài 6-05: Điều tra pod đáng ngờ và làm container immutable
**Domain:** Monitoring, Logging & Runtime Security | **Độ khó:** Medium | **Thời gian:** 15 phút | **Chạm mục README:** 6.1, 6.5 (Behavioral analytics, immutable container)
**Context/Node:** context hiện tại, namespace `cks-605`.

## Đề bài
Namespace `cks-605` có 3 deployment: `frontend`, `backend`, `report-gen`. Ban bảo mật nghi ngờ có pod đang chạy process lạ (giống crypto miner tên `xmrig`).

1. Xác định **pod** đang chạy process `xmrig` bằng cách kiểm tra process bên trong các pod. Ghi tên pod vào `/root/cks-605/suspicious-pod.txt`, sau đó xoá toàn bộ deployment sở hữu pod đó (để pod không được tạo lại).
2. Deployment `frontend` phải trở thành container **immutable**: `readOnlyRootFilesystem: true` nhưng nginx vẫn chạy và phục vụ request bình thường.
3. Deployment `backend` đang chạy `privileged: true`. Gỡ quyền đó và đặt `allowPrivilegeEscalation: false`, pod vẫn phải chạy ổn.

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 6-05

## Verify
`bash verify.sh`

## Gợi ý
- `kubectl exec <pod> -- ps` trong từng pod; thử vòng lặp trên `kubectl get pods -o name`.
- nginx với root filesystem read-only cần các thư mục ghi được: dùng `emptyDir`.
- https://kubernetes.io/docs/tasks/configure-pod-container/security-context/

<details><summary>Đáp án</summary>

```bash
for p in $(kubectl get pods -n cks-605 -o name); do echo "== $p"; kubectl exec -n cks-605 $p -- ps 2>/dev/null | grep -i xmrig; done
# pod của deployment report-gen có dòng "/tmp/.xmrig sleep 7200"
echo <ten-pod> > /root/cks-605/suspicious-pod.txt
kubectl delete deploy report-gen -n cks-605      # xoá pod đơn lẻ sẽ bị ReplicaSet tạo lại
kubectl -n cks-605 patch deploy backend --type=json -p='[
 {"op":"replace","path":"/spec/template/spec/containers/0/securityContext","value":{"privileged":false,"allowPrivilegeEscalation":false}}]'
kubectl -n cks-605 edit deploy frontend
```
Phần của `frontend`:
```yaml
      containers:
      - name: nginx
        securityContext: {readOnlyRootFilesystem: true}
        volumeMounts:
        - {name: cache, mountPath: /var/cache/nginx}
        - {name: run, mountPath: /var/run}
      volumes:
      - {name: cache, emptyDir: {}}
      - {name: run, emptyDir: {}}
```
Bẫy: xoá pod thay vì deployment thì pod độc hại mọc lại; nginx crash vì thiếu emptyDir cho `/var/cache/nginx` và `/var/run`; chỉ bỏ `privileged` mà không đặt `allowPrivilegeEscalation: false` là chưa đủ.
</details>
