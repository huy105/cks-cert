# Bài 5-03: Static analysis — sửa manifest (kubesec) và Dockerfile (hadolint)
**Domain:** 5 Supply Chain Security | **Độ khó:** Medium | **Thời gian:** 15 phút | **Chạm mục README:** 5.2, 5.4
**Context/Node:** context hiện tại, namespace `cks-503`, thư mục làm việc `/tmp/cks-503/`.

**Yêu cầu:** đã cài `kubesec` và `hadolint` (setup sẽ kiểm tra).

## Đề bài
Trong `/tmp/cks-503/` có `pod.yaml` (pod `app`, đang chạy trong `cks-503`), `Dockerfile` và `main.go`.
1. Sửa **`pod.yaml`** (sửa trực tiếp file) để đạt:
   - không `privileged`, không `hostNetwork`, không `hostPID`
   - image có tag cố định (không `latest`)
   - `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true`
   - chạy non-root: `runAsNonRoot: true`, `runAsUser` khác 0
   - drop toàn bộ capabilities (`ALL`), `seccompProfile: RuntimeDefault`
   - đặt `resources.limits` cho cpu và memory
   Sau đó apply lại để pod `app` trong `cks-503` chạy bản đã sửa (Running). `kubesec scan pod.yaml` không được báo `critical`.
2. Sửa **`Dockerfile`** để `hadolint Dockerfile` không còn cảnh báo mức warning trở lên và:
   - dùng multi-stage build (≥ 2 stage `FROM`), base image pin tag (không `latest`)
   - stage cuối chạy bằng user non-root (`USER` khác `root`/`0`)
   - không chứa secret trong `ENV`/`ARG` (hiện có `DB_PASSWORD`) và không dùng `ADD` tải URL

## Setup (agent chạy)
`bash setup.sh`   # hoặc: ../../run.sh setup 5-03

## Verify
`bash verify.sh`

## Gợi ý
- https://kubernetes.io/docs/concepts/security/pod-security-standards/ (Restricted profile)
- https://docs.docker.com/build/building/best-practices/
- Pod không sửa được hầu hết field tại chỗ: `kubectl replace --force -f pod.yaml`.

<details><summary>Đáp án</summary>

pod.yaml:
```yaml
apiVersion: v1
kind: Pod
metadata: {name: app, namespace: cks-503, labels: {app: app}}
spec:
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep","3600"]
    resources:
      limits: {cpu: 100m, memory: 64Mi}
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
      runAsNonRoot: true
      runAsUser: 10001
      capabilities: {drop: ["ALL"]}
      seccompProfile: {type: RuntimeDefault}
```
`kubectl replace --force -f pod.yaml`

Dockerfile:
```dockerfile
FROM golang:1.22-alpine AS build
WORKDIR /src
COPY main.go .
RUN CGO_ENABLED=0 go build -o /out/app main.go

FROM gcr.io/distroless/static:nonroot
COPY --from=build /out/app /app
USER 65532:65532
ENTRYPOINT ["/app"]
```
Bẫy: `runAsNonRoot` cần `runAsUser` dạng số khi image không khai báo USER số; `seccompProfile` đặt ở securityContext container (hoặc pod); secret trong `ENV` nằm vĩnh viễn trong layer/history (dùng `--secret` của BuildKit hoặc inject lúc runtime bằng Secret).
</details>
