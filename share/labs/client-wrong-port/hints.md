`kubectl get service api`: which port does the Service expose?
---
Clients talk to the Service `port`; `targetPort` is the pod side. Port
8080 is not open on the Service.
---
`kubectl set env deployment/worker API_URL=http://api/`.
