The logs stop in the middle of the start, without any error. The reason is
recorded by the kubelet: `kubectl describe pod <pod>`, under `Last State`.
---
`Reason: OOMKilled` with exit code 137: the kernel killed the process when
it went over its memory limit. Compare the limit with what the app loads.
---
Raise the memory limit above the 48 MB the app needs:
`kubectl set resources deployment/cache --limits=memory=<size>`.
