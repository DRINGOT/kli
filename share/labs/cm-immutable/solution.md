# Solution

The ConfigMap refuses any change:

    kubectl -n lab-cm-immutable patch configmap flags -p '{"data":{"NEW_CART":"on"}}'
    The ConfigMap "flags" is invalid: data: Forbidden: field is immutable when `immutable` is set

Publish a new version and switch the Deployment to it; the change of the
pod template rolls out new pods:

```bash
kubectl -n lab-cm-immutable apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: flags-v2
immutable: true
data:
  NEW_CART: "on"
YAML
kubectl -n lab-cm-immutable patch deployment checkout --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/envFrom/0/configMapRef/name","value":"flags-v2"}]'
```
