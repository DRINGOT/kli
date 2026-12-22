# Solution

The pod events give the cause:

    kubectl -n lab-secret-volume-missing describe pod -l app=gateway
    MountVolume.SetUp failed for volume "tls" : secret "gateway-tls" not found

Create the Secret with the keys the app expects, then restart the rollout
instead of waiting for the next mount retry:

```bash
kubectl -n lab-secret-volume-missing create secret generic gateway-tls --from-literal=tls.crt=dummy-cert --from-literal=tls.key=dummy-key
kubectl -n lab-secret-volume-missing rollout restart deployment/gateway
```

With real files, `kubectl create secret tls gateway-tls --cert=... --key=...`
creates the same two keys.
