`kubectl get job resize -o yaml`: read the fields of `spec`.
---
`parallelism` is the number of pods a Job runs at a time. At 0, it runs
none. Unlike the pod template, it can be changed.
---
`kubectl patch job resize -p '{"spec":{"parallelism":1}}'`.
