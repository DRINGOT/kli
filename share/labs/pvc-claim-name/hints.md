`kubectl describe pod <pod>`: the FailedScheduling event names the claim
the pod asks for.
---
`persistentvolumeclaim "uploads-pvc" not found`. List the claims that
exist: `kubectl get pvc`.
---
Reference the existing claim: a JSON patch on
`/spec/template/spec/volumes/0/persistentVolumeClaim/claimName`, or
`kubectl edit deployment uploads`.
