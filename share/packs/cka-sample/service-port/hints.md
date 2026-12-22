Endpoints exist, so the selector is fine. "Connection refused" means the
traffic reaches the pod on a port nobody listens on.
---
Compare the port the Service forwards to (`kubectl describe service web`,
TargetPort) with the port the container listens on (`kubectl get pod -l
app=web -o yaml`, the `httpd -p` argument and `containerPort`).
---
Set the Service `targetPort` to the container port with `kubectl edit
service web`, or with a JSON patch on `/spec/ports/0/targetPort`.
