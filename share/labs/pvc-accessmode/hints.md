`kubectl describe pvc media`: the provisioner explains why it fails.
---
The claim asks for `ReadWriteMany`. local-path creates a directory on one
node, so it only offers single-node access modes.
---
Access modes cannot be changed on a claim: scale the Deployment to 0,
delete the claim, recreate it with `ReadWriteOnce`, scale back to 1.
