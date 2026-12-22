# Is a directory: subPath names a missing key

The `gateway` Deployment in namespace `lab-subpath-missing-key` mounts a
single file from the ConfigMap `gateway-config` with `subPath`, so that
the rest of `/etc/gateway` stays untouched. The pod crashes, and the logs
make no sense: the config file is a directory.

Mission: mount the real file. Keep the subPath mount; do not change the
ConfigMap.

Done when: `kubectl -n lab-subpath-missing-key get deployment gateway` shows 1/1.
