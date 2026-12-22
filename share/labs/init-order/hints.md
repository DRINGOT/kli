`kubectl logs <pod> -c <init container>`: the names are in
`kubectl get deployment site -o yaml`, under `initContainers`.
---
Init containers run one at a time, in list order, each to completion. The
first one waits for something that the second one produces.
---
Swap them: a JSON patch `move` from `/spec/template/spec/initContainers/1`
to `/spec/template/spec/initContainers/0`.
