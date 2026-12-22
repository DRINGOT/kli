The selector is right (`kubectl get endpointslices` lists the pod IPs).
Look at the ports: `kubectl describe service api`.
---
`TargetPort: http/TCP`, and the endpoint slice has no port. A named
targetPort is looked up among the container ports of each pod:
`kubectl get deployment api -o yaml`, under `ports`.
---
Target the name the container really uses (or its number):
`kubectl patch service api --type=json -p
'[{"op":"replace","path":"/spec/ports/0/targetPort","value":"<name>"}]'`.
