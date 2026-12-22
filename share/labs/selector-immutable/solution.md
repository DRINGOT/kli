# Solution

The selector of a Deployment cannot be changed in place:

    kubectl -n lab-selector-immutable patch deployment payments -p '{"spec":{"selector":{"matchLabels":{"app":"payments"}}}}'
    The Deployment "payments" is invalid: spec.selector: Invalid value: ... field is immutable

Delete it and create it again with the right labels:

```bash
kubectl -n lab-selector-immutable delete deployment payments
kubectl -n lab-selector-immutable apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payments
spec:
  replicas: 2
  selector:
    matchLabels: {app: payments}
  template:
    metadata:
      labels: {app: payments}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: payments
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo payments > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
YAML
```
