Start with the endpoints: `kubectl describe service store`. Empty
endpoints mean a selector problem.
---
Once the endpoints are filled, the connection may still be refused. Check
where the Service sends traffic (`TargetPort`) and where the app listens
(`kubectl logs`, `containerPort`).
---
Both must be fixed: selector `app=store` and targetPort `8080`. One merge
patch can do both.
