# ContainerCreating: the mounted Secret does not exist

The `gateway` pod in namespace `lab-secret-volume-missing` has been in
ContainerCreating for minutes. It mounts its TLS material from a Secret
that the release notes forgot to mention.

Mission: find out what the pod waits for, and provide it. The app only
checks that the files `tls.crt` and `tls.key` exist; any content will do.

Done when: `kubectl -n lab-secret-volume-missing get deployment gateway` shows 1/1.
