# Solution

The Service is exposed on another node port:

    kubectl -n lab-nodeport-mismatch get service web    # 80:30081/TCP

```bash
kubectl -n lab-nodeport-mismatch patch service web --type=json -p '[{"op":"replace","path":"/spec/ports/0/nodePort","value":30080}]'
```
