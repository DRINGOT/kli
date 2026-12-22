# Solution

The two containers mount two different emptyDir volumes:

    kubectl -n lab-emptydir-not-shared describe pod -l app=web   # app: /logs from logs, tailer: /logs from tailer-logs

```bash
kubectl -n lab-emptydir-not-shared patch deployment web --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/1/volumeMounts/0/name","value":"logs"}]'
```
