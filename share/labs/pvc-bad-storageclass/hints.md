The pod waits for its volume. Look at the claim:
`kubectl describe pvc data`, and at its events.
---
The claim asks for a StorageClass that this cluster does not have. List the
ones that exist: `kubectl get storageclass`.
---
`storageClassName` cannot be changed on an existing claim. Scale the
Deployment to 0, delete the claim, recreate it with the `standard` class,
then scale back to 1.
