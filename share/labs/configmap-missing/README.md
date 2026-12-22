# CreateContainerConfigError: the ConfigMap does not exist

The `notifier` Deployment in namespace `lab-configmap-missing` takes all
its settings from the ConfigMap `notifier-config`. Its pod never starts.

Mission: provide what the pod needs. The app wants `SMTP_HOST=mail.internal`
and `SMTP_PORT=25`.

Done when: `kubectl -n lab-configmap-missing get deployment notifier` shows 1/1.
