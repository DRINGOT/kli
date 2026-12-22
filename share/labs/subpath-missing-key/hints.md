`kubectl logs <pod> --previous`: `/etc/gateway/gateway.conf` is a
directory. Who created it?
---
With `subPath`, a name that does not exist in the volume is created as an
empty directory and mounted. Compare the subPath with the keys of
`kubectl get configmap gateway-config -o yaml`.
---
Use the real key as subPath: JSON patch on
`/spec/template/spec/containers/0/volumeMounts/0/subPath`.
