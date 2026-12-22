# Solution

Check the permission as the ServiceAccount, then read both RBAC objects:

    kubectl -n lab-rbac-rolebinding auth can-i list pods --as=system:serviceaccount:lab-rbac-rolebinding:monitor   # no
    kubectl -n lab-rbac-rolebinding describe role pod-reader                # Verbs: [get]
    kubectl -n lab-rbac-rolebinding describe rolebinding monitor-pod-reader # ServiceAccount monitoring

Two mistakes: the Role cannot list, and the binding names an account that
does not exist. Fix the verbs, then bind the real ServiceAccount (the
subjects of a binding can be edited, its roleRef cannot):

```bash
kubectl -n lab-rbac-rolebinding patch role pod-reader --type=json -p '[{"op":"replace","path":"/rules/0/verbs","value":["get","list","watch"]}]'
kubectl -n lab-rbac-rolebinding patch rolebinding monitor-pod-reader --type=json -p '[{"op":"replace","path":"/subjects/0/name","value":"monitor"}]'
kubectl -n lab-rbac-rolebinding auth can-i list pods --as=system:serviceaccount:lab-rbac-rolebinding:monitor
```
