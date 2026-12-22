# Solution

The claim events give the cause:

    kubectl -n lab-pvc-bad-storageclass describe pvc data
    storageclass.storage.k8s.io "fast-ssd" not found
    kubectl get storageclass          # standard (default)

The class of a claim is immutable: recreate the claim with `standard`. Stop
the pod first so that the claim is not in use:

```bash
kubectl -n lab-pvc-bad-storageclass scale deployment/db --replicas=0
kubectl -n lab-pvc-bad-storageclass delete pvc data --wait=true
kubectl -n lab-pvc-bad-storageclass apply -f - <<'YAML'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
spec:
  storageClassName: standard
  accessModes: [ReadWriteOnce]
  resources:
    requests: {storage: 100Mi}
YAML
kubectl -n lab-pvc-bad-storageclass scale deployment/db --replicas=1
```
