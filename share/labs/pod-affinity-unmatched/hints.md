`kubectl describe pod <api pod>`: the FailedScheduling event names the
rule that fails.
---
`didn't match pod affinity rules`: the required term selects pods by
label. Compare with `kubectl get pods --show-labels`.
---
Fix the label value of the term: JSON patch on
`/spec/template/spec/affinity/podAffinity/requiredDuringSchedulingIgnoredDuringExecution/0/labelSelector/matchLabels/app`.
