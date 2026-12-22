The container was never created, so there are no logs. Read the events:
`kubectl describe pod <pod>`.
---
`container has runAsNonRoot and image will run as root`. The image does
not declare a user, so it defaults to uid 0. The pod can choose the user
itself.
---
Keep `runAsNonRoot` and add `runAsUser: <non-zero uid>` to the pod
`securityContext`: `kubectl patch deployment api -p
'{"spec":{"template":{"spec":{"securityContext":{"runAsUser":1000}}}}}'`.
