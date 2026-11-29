# Bài 3-03: Hardening securityContext cho Deployment
**Domain:** System Hardening | **Độ khó:** Easy | **Thời gian:** 8 phút | **Chạm mục README:** 3.3
**Context/Node:** context hiện tại, namespace `cks-303`. Không cần thao tác trên node.

## Đề bài
Deployment `api` trong namespace `cks-303` (container `app`, port 8080) đang chạy rất thiếu an toàn: chạy root, `privileged`, thêm capability `SYS_ADMIN`, cho phép privilege escalation, ghi được root filesystem.

Sửa Deployment `api` (giữ nguyên tên, image, replicas = 2) sao cho container `app`:
- không `privileged`, không còn capability thêm vào, `drop: ["ALL"]`;
- `allowPrivilegeEscalation: false`;
- `runAsNonRoot: true`, chạy bằng UID `10001`;
- `readOnlyRootFilesystem: true`;
- seccomp `RuntimeDefault`.

Ứng dụng vẫn phải chạy bình thường: deployment Available đủ 2 replica và trả `ok` ở `http://localhost:8080` (app cần ghi file tạm vào `/tmp` lúc khởi động, hãy xử lý mà KHÔNG tắt readOnlyRootFilesystem).

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 3-03

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/tasks/configure-pod-container/security-context/ (✅)
- Rootfs read-only thì chỗ cần ghi dùng `emptyDir` mount vào đường dẫn đó.
- Xem log pod nếu CrashLoopBackOff: `kubectl -n cks-303 logs deploy/api`.

<details><summary>Đáp án</summary>

```
kubectl -n cks-303 edit deploy api
```
Phần `spec.template.spec`:
```yaml
      securityContext:
        runAsNonRoot: true
        runAsUser: 10001
        seccompProfile:
          type: RuntimeDefault
      containers:
      - name: app
        # ... giữ image/command/ports
        securityContext:
          privileged: false
          allowPrivilegeEscalation: false
          readOnlyRootFilesystem: true
          capabilities:
            drop: ["ALL"]
        volumeMounts:
        - name: tmp
          mountPath: /tmp
      volumes:
      - name: tmp
        emptyDir: {}
```
Bẫy: bật `readOnlyRootFilesystem` mà quên `emptyDir` cho `/tmp` -> app crash (`mkdir: Read-only file system`); phải xoá cả `capabilities.add: [SYS_ADMIN]`, không chỉ thêm `drop`.
</details>
