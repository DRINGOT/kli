Evictions respect PodDisruptionBudgets: `kubectl get pdb` lists them, with
the number of disruptions each one allows right now.
---
`kubectl describe pdb web`: it requires 2 available pods, and the
Deployment runs exactly 2. Evicting any pod would break the budget.
---
Lower the requirement: `kubectl patch pdb web --type=merge -p
'{"spec":{"minAvailable":1}}'` (or use `maxUnavailable: 1`).
