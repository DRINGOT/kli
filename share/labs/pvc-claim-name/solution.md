# Solution

The pod asks for a claim that does not exist:

    kubectl -n lab-pvc-claim-name describe pod -l app=uploads
    persistentvolumeclaim "uploads-pvc" not found
    kubectl -n lab-pvc-claim-name get pvc       # uploads-data   Pending   ...   standard

The claim is Pending only because `standard` binds on first use. Point the
Deployment at it:

```bash
kubectl -n lab-pvc-claim-name patch deployment uploads --type=json -p '[{"op":"replace","path":"/spec/template/spec/volumes/0/persistentVolumeClaim/claimName","value":"uploads-data"}]'
```
