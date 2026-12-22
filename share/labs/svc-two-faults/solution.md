# Solution

Two faults: the selector matches no pod, and the targetPort is not the
port of the app.

    kubectl -n lab-svc-two-faults describe service store    # Selector: app=store-front, TargetPort: 80/TCP, Endpoints: <none>
    kubectl -n lab-svc-two-faults get pods --show-labels    # app=store
    kubectl -n lab-svc-two-faults get deployment store -o jsonpath='{.spec.template.spec.containers[0].ports}'   # 8080

```bash
kubectl -n lab-svc-two-faults patch service store --type=merge -p '{"spec":{"selector":{"app":"store"},"ports":[{"port":80,"targetPort":8080}]}}'
```
