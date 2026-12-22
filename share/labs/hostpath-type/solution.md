# Solution

The kubelet refuses the mount:

    kubectl -n lab-hostpath-type describe pod -l app=spool
    MountVolume.SetUp failed for volume "spool" : hostPath type check failed: /tmp/kli-lab-spool-1766000000 is not a directory

Let the kubelet create the directory:

```bash
kubectl -n lab-hostpath-type patch deployment spool --type=json -p '[{"op":"replace","path":"/spec/template/spec/volumes/0/hostPath/type","value":"DirectoryOrCreate"}]'
```
