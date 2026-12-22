# CrashLoopBackOff of a task that succeeded

In namespace `lab-pod-restart-always`, the `migrate` pod is in
CrashLoopBackOff. Its logs say `migration done`, and it exits with code 0.
It runs the migration again and again.

Mission: run the migration exactly once, the Kubernetes way: replace the
pod with a Job called `migrate`.

Done when: there is no pod named `migrate`, and
`kubectl -n lab-pod-restart-always get job migrate` shows a completion of 1/1.
