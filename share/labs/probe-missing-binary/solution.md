# Solution

The probe cannot even run:

    kubectl -n lab-probe-missing-binary describe pod -l app=status
    Readiness probe errored: ... exec: "curl": executable file not found in $PATH

Use a tool that exists in the image:

```bash
kubectl -n lab-probe-missing-binary patch deployment status --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/exec/command","value":["wget","-q","-O","/dev/null","http://localhost:8080/"]}]'
```
