# Solution

The claim asks for more than the volume offers:

    kubectl -n lab-pv-static-mismatch describe pvc archive   # no persistent volumes available ... 2Gi
    kubectl get pv lab-pv-static-mismatch-archive            # 1Gi  RWO  Retain  Available  manual

Recreate the claim with a request the volume can satisfy:

```bash
kubectl -n lab-pv-static-mismatch scale deployment/archive --replicas=0
kubectl -n lab-pv-static-mismatch delete pvc archive --wait=true
kubectl -n lab-pv-static-mismatch apply -f - <<'YAML'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: archive
spec:
  storageClassName: manual
  accessModes: [ReadWriteOnce]
  resources:
    requests: {storage: 1Gi}
YAML
kubectl -n lab-pv-static-mismatch scale deployment/archive --replicas=1
```
