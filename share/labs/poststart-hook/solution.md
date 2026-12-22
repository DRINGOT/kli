# Solution

The events show the hook failing, then the kubelet killing the container:

    kubectl -n lab-poststart-hook describe pod -l app=agent
    Exec lifecycle hook ([/opt/register.sh]) ... failed ... no such file or directory
    Mounts: /opt/scripts from scripts (ro)

Call the script where it is mounted:

```bash
kubectl -n lab-poststart-hook patch deployment agent --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/lifecycle/postStart/exec/command","value":["sh","/opt/scripts/register.sh"]}]'
```
