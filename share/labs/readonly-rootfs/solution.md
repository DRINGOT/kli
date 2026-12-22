# Solution

The logs give the cause:

    kubectl -n lab-readonly-rootfs logs deployment/renderer --previous
    mkdir: can't create directory '/tmp/cache': Read-only file system

The root filesystem is read-only, as intended. Give the app a writable
scratch volume at `/tmp`:

```bash
kubectl -n lab-readonly-rootfs patch deployment renderer --type=json -p '[{"op":"add","path":"/spec/template/spec/volumes","value":[{"name":"tmp","emptyDir":{}}]},{"op":"add","path":"/spec/template/spec/containers/0/volumeMounts","value":[{"name":"tmp","mountPath":"/tmp"}]}]'
```
