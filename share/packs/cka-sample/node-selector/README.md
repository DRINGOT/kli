# Pending pod: nodeSelector matches no node

CKA domain: Workloads & Scheduling.

In namespace `lab-cka-sample-node-selector`, the `cache` Deployment was
written for a cluster with SSD nodes. Here its pod stays Pending.

Mission: get the pod scheduled and Ready. There is more than one valid fix.

Done when: `kubectl -n lab-cka-sample-node-selector get deployment cache` shows 1/1.
