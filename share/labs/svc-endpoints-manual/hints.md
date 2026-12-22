`kubectl describe service legacy-db`: look at the Selector and the
Endpoints. Then `kubectl get endpointslices -o wide`.
---
Without a selector, nothing manages the endpoints: someone wrote an
EndpointSlice by hand, with an address that no longer exists.
---
Give the Service a selector (`kubectl set selector service legacy-db
app=db`) and delete the hand-written slice (the one without the
`endpointslice.kubernetes.io/managed-by` label).
