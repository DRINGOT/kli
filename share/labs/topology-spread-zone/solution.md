# Solution

The nodes have no zone label, so no node satisfies the constraint:

    kubectl -n lab-topology-spread-zone describe pod -l app=frontend   # didn't match pod topology spread constraints (missing required label)
    kubectl get nodes -L topology.kubernetes.io/zone                   # empty

Keep spreading, as a preference:

```bash
kubectl -n lab-topology-spread-zone patch deployment frontend --type=json -p '[{"op":"replace","path":"/spec/template/spec/topologySpreadConstraints/0/whenUnsatisfiable","value":"ScheduleAnyway"}]'
```
