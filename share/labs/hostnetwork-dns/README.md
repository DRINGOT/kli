# Bad address: hostNetwork pod uses the node DNS

The `node-exporter` Deployment in namespace `lab-hostnetwork-dns` runs in
the network namespace of the node (`hostNetwork: true`). It must push to
the `collector` Service, but the name does not resolve from it, and the
pod is never Ready.

Mission: keep `hostNetwork: true` and make cluster names resolve.

Done when: `kubectl -n lab-hostnetwork-dns get deployment node-exporter` shows 1/1.
