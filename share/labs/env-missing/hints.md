The app says why it stops: `kubectl logs <pod> --previous`.
---
It needs a variable that the container does not have. See what is set:
`kubectl set env deployment/billing --list`.
---
Add it: `kubectl set env deployment/billing DATABASE_URL=...`.
