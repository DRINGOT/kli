# Missing replicas: the pod quota is full

The `queue` Deployment in namespace `lab-quota-pod-count` asks for 3
replicas, but only 1 pod exists, and nothing is Pending.

Mission: find what limits the pod count, and let the 3 replicas run. The
namespace may hold up to 5 pods.

Done when: `kubectl -n lab-quota-pod-count get deployment queue` shows 3/3.
