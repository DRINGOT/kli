# Solution

The pod events give the cause:

    kubectl -n lab-run-as-nonroot describe pod -l app=api
    Error: container has runAsNonRoot and image will run as root

busybox has no USER, so it runs as uid 0. Pick a non-root uid in the pod:

```bash
kubectl -n lab-run-as-nonroot patch deployment api -p '{"spec":{"template":{"spec":{"securityContext":{"runAsUser":1000,"runAsGroup":1000}}}}}'
```

The logs of the new pod show `running as uid 1000`.
