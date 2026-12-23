# Bài 6-08: Đảm bảo container immutable lúc runtime
**Domain:** Monitoring, Logging & Runtime Security | **Độ khó:** Medium | **Thời gian:** 15 phút | **Chạm mục README:** 6.5 (Immutability of containers at runtime)
**Context/Node:** context hiện tại, namespace `cks-608`.

## Đề bài
Chính sách công ty: một pod được coi là **immutable** khi **mọi** container có `readOnlyRootFilesystem: true` và **không** `privileged`.

1. Trong namespace `cks-608`, **xoá** các **pod đơn lẻ** (không thuộc deployment) không immutable. Giữ nguyên các pod đạt chính sách.
2. **Sửa** (không xoá) deployment `web` để immutable; nginx vẫn chạy đủ 2 replica và phục vụ request.
3. **Sửa** deployment `logger` để immutable; app vẫn phải ghi được vào `/var/log/app/` và `/tmp` (dùng `emptyDir`).

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 6-08

## Verify
`bash verify.sh`

## Gợi ý
- Liệt kê securityContext của mọi container bằng `-o custom-columns` hoặc `jsonpath`, đừng chỉ xem container đầu tiên.
- nginx cần ghi vào `/var/cache/nginx` và `/var/run`.
- https://kubernetes.io/docs/tasks/configure-pod-container/security-context/

<details><summary>Đáp án</summary>

```bash
kubectl -n cks-608 get pods -o custom-columns='NAME:.metadata.name,RO:.spec.containers[*].securityContext.readOnlyRootFilesystem,PRIV:.spec.containers[*].securityContext.privileged'
# billing: không có RO; search: privileged; reports: container thứ 2 RO=false
kubectl -n cks-608 delete pod billing search reports
kubectl -n cks-608 edit deploy web
kubectl -n cks-608 edit deploy logger
```
`web`:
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
`logger`:
```yaml
      containers:
      - name: app
        securityContext:
          privileged: false
          readOnlyRootFilesystem: true
        volumeMounts:
        - {name: logs, mountPath: /var/log/app}
        - {name: tmp, mountPath: /tmp}
      volumes:
      - {name: logs, emptyDir: {}}
      - {name: tmp, emptyDir: {}}
```
Bẫy hay gặp: bỏ sót container phụ trong pod nhiều container; pod RO nhưng `privileged: true` vẫn vi phạm (privileged có thể remount filesystem); quên `privileged` ở deployment `logger`.
</details>
