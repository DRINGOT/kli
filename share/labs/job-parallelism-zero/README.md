# Job with no pod: parallelism is 0

In namespace `lab-job-parallelism-zero`, the `resize` Job has been
"running" for an hour without a single pod. It is not suspended.

Mission: find what keeps the Job idle, and let it complete.

Done when: `kubectl -n lab-job-parallelism-zero get job resize` shows a completion of 1/1.
