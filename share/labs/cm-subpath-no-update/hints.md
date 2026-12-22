Compare the ConfigMap with the file in a pod: `kubectl exec deploy/banner
-- cat /etc/banner/feature`.
---
A ConfigMap volume is refreshed in place, but not a file mounted with
`subPath`: it is a copy made when the container started.
---
Restart the pods (`kubectl rollout restart deployment/banner`). Dropping
`subPath` would make future updates arrive by themselves.
