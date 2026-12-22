# Solution

The Service forwards the wrong protocol:

    kubectl -n lab-svc-protocol-udp get service metrics    # 80/UDP

```bash
kubectl -n lab-svc-protocol-udp patch service metrics --type=json -p '[{"op":"replace","path":"/spec/ports/0/protocol","value":"TCP"}]'
```
