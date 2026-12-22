# Solution

The logs give the cause:

    kubectl -n lab-command-typo logs deployment/poller --previous
    poller started
    sh: slep: not found

Fix the command:

```bash
kubectl -n lab-command-typo patch deployment poller --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/command","value":["sh","-c","echo poller started; touch /tmp/ready; exec sleep 3600"]}]'
```
