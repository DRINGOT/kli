`kubectl get service payments -o wide`: an ExternalName Service is only a
DNS alias (CNAME) to the name in EXTERNAL-IP.
---
Compare that name with the real Service: `kubectl get services`.
---
`kubectl patch service payments -p
'{"spec":{"externalName":"payment-api.<namespace>.svc.cluster.local"}}'`.
