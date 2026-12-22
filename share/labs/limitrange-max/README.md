# Pods rejected: memory limit above the LimitRange maximum

The `report` Deployment in namespace `lab-limitrange-max` shows 0/1 and has
no pod. Other teams deploy to this namespace without trouble.

Mission: find out why the pod is refused, and fix the Deployment. The
namespace policy must stay.

Done when: `kubectl -n lab-limitrange-max get deployment report` shows 1/1.
