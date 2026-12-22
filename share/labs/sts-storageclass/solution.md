# Solution

The claim template asks for a class that does not exist:

    kubectl -n lab-sts-storageclass describe pvc data-queue-0   # storageclass.storage.k8s.io "fast-ssd" not found

The claim template is immutable: recreate the StatefulSet and its claim.

```bash
kubectl -n lab-sts-storageclass delete statefulset queue
kubectl -n lab-sts-storageclass delete pvc data-queue-0 --wait=true
kubectl -n lab-sts-storageclass apply -f - <<'YAML'
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: queue
spec:
  serviceName: queue
  replicas: 1
  selector:
    matchLabels: {app: queue}
  template:
    metadata:
      labels: {app: queue}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: queue
          image: busybox:1.36
          command: ["sh", "-c", "date >> /data/boot && touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: data, mountPath: /data}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
  volumeClaimTemplates:
    - metadata:
        name: data
      spec:
        storageClassName: standard
        accessModes: [ReadWriteOnce]
        resources:
          requests: {storage: 100Mi}
YAML
```
