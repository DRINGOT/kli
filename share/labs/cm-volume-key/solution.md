# Solution

The mount asks for a key that the ConfigMap does not have:

    kubectl -n lab-cm-volume-key describe pod -l app=render
    MountVolume.SetUp failed for volume "config" : configmap references non-existent config key: app.yaml

```bash
kubectl -n lab-cm-volume-key patch deployment render --type=json -p '[{"op":"replace","path":"/spec/template/spec/volumes/0/configMap/items/0/key","value":"app.yml"}]'
```
