# Solution

The app only listens on the loopback interface of the pod:

    kubectl -n lab-localhost-bind get deployment api -o jsonpath='{.spec.template.spec.containers[0].command}'   # httpd ... -p 127.0.0.1:8080

```bash
kubectl -n lab-localhost-bind patch deployment api --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/command","value":["sh","-c","mkdir -p /www && echo api > /www/index.html && exec httpd -f -p 8080 -h /www"]}]'
```
