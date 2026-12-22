Selector, endpoints and targetPort are fine. Try the pod IP directly from
the client: `kubectl exec deploy/client -- wget -qO- -T 2 http://<pod ip>:8080`.
---
The probe runs `wget http://127.0.0.1:8080` inside the pod, so it passes.
What address does httpd listen on? Read the command of the container.
---
Make httpd listen on every interface: `-p 8080` instead of
`-p 127.0.0.1:8080` (JSON patch on the container command).
