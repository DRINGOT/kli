# Cannot edit: the ConfigMap is immutable

In namespace `lab-cm-immutable`, the `checkout` pods wait for the feature
flag `NEW_CART=on`, set in the ConfigMap `flags`. Every attempt to change
the ConfigMap is refused.

Mission: switch `NEW_CART` to `on` and get the pods Ready. The pods must
keep reading their flags from an immutable ConfigMap.

Done when: `kubectl -n lab-cm-immutable get deployment checkout` shows 1/1.
