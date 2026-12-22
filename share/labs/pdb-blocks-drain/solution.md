# Solution

The budget leaves no room for an eviction:

    kubectl -n lab-pdb-blocks-drain get pdb web
    NAME   MIN AVAILABLE   MAX UNAVAILABLE   ALLOWED DISRUPTIONS
    web    2               N/A               0

With `minAvailable` equal to the replica count, a drain waits forever.
Allow one pod at a time to go:

```bash
kubectl -n lab-pdb-blocks-drain patch pdb web --type=merge -p '{"spec":{"minAvailable":1}}'
```
