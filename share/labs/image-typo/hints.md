Look at the STATUS column of `kubectl get pods`. A pod that never started
has no logs: the explanation is in its events (`kubectl describe pod <pod>`).
---
The events say the image cannot be pulled, and they quote the exact image
reference. Read the tag character by character.
---
Replace the image: `kubectl set image deployment/web web=<image>:<tag>`
(`web=` is the container name).
