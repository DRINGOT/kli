No pod and no error: start from the owner. `kubectl get deployment
frontend` shows READY, UP-TO-DATE and AVAILABLE.
---
READY is 0/0: the Deployment asks for no pod at all. Its annotations may
tell why: `kubectl describe deployment frontend`.
---
Set the replica count back: `kubectl scale deployment/frontend --replicas=2`.
