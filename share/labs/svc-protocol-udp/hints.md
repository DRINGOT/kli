`kubectl get service metrics`: read the PORT(S) column to the end.
---
`80/UDP`: the Service only forwards UDP on that port, and HTTP is TCP.
---
JSON patch on `/spec/ports/0/protocol` with `TCP`.
