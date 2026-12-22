# Init:0/2 forever: init containers in the wrong order

The `site` Deployment in namespace `lab-init-order` has two init
containers: one renders the config, the other validates it. The pod has
been in `Init:0/2` for a long time.

Mission: find out what blocks the init phase, and fix the Deployment
without removing an init container.

Done when: `kubectl -n lab-init-order get deployment site` shows 1/1.
