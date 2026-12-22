# CrashLoopBackOff: read-only root filesystem

The `renderer` Deployment in namespace `lab-readonly-rootfs` was hardened
with `readOnlyRootFilesystem: true`. Since then it crashes at start.

Mission: make the pod run while keeping the root filesystem read-only.

Done when: `kubectl -n lab-readonly-rootfs get deployment renderer` shows 1/1.
