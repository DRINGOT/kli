`kubectl get service web`: the PORT(S) column reads `port:nodePort/TCP`.
---
The Service listens on node port 30081, not 30080. A nodePort can be
changed in place.
---
JSON patch on `/spec/ports/0/nodePort` with `30080`.
