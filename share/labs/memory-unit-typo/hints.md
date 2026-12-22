`kubectl describe pod <pod>`: read the state of the container and the
events.
---
The suffix `m` means milli (1/1000), for memory too. `128m` is 0.128
bytes; no process can run with that. Mebibytes are `Mi`.
---
`kubectl set resources deployment/thumbs --requests=memory=64Mi
--limits=memory=128Mi`.
