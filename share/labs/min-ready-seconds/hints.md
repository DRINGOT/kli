`kubectl get deployment api`: compare READY and AVAILABLE.
---
A pod counts as available only after it has been Ready for
`minReadySeconds`. Read that field in `kubectl get deployment api -o yaml`.
---
`kubectl patch deployment api -p '{"spec":{"minReadySeconds":5}}'`.
