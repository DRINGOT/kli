# Solution

The pod events explain why it is Pending:

    kubectl -n lab-taint-unschedulable describe pod -l app=batch
    0/1 nodes are available: 1 node(s) had untolerated taint {kli-lab/maintenance: true}

The maintenance taint was left on the nodes. Remove it (trailing dash):

```bash
kubectl taint nodes --all kli-lab/maintenance:NoSchedule-
```

The other valid fix keeps the taint and adds a toleration for
`kli-lab/maintenance` to `spec.template.spec.tolerations` of the Deployment.
