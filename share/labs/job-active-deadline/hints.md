`kubectl describe job reindex`: read the conditions and their reason.
---
`DeadlineExceeded`: `activeDeadlineSeconds` caps the run time of the whole
Job, retries included. Compare with the time the work needs.
---
A failed Job does not restart. Delete it and apply it again with a larger
`activeDeadlineSeconds` (`kubectl get job reindex -o yaml` is a start).
