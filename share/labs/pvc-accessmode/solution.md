# Solution

The provisioner refuses the access mode:

    kubectl -n lab-pvc-accessmode describe pvc media
    failed to provision volume ... NodePath only supports ReadWriteOnce and ReadWriteOncePod access modes

Recreate the claim with a mode local-path supports:

```bash
kubectl -n lab-pvc-accessmode scale deployment/media --replicas=0
kubectl -n lab-pvc-accessmode delete pvc media --wait=true
kubectl -n lab-pvc-accessmode apply -f - <<'YAML'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: media
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests: {storage: 100Mi}
YAML
kubectl -n lab-pvc-accessmode scale deployment/media --replicas=1
```
