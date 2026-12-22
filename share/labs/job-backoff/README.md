# Job failed: BackoffLimitExceeded

In namespace `lab-job-backoff`, the nightly `backup` Job is marked Failed.
It archives `/etc/hostname` into `/tmp/backup.tgz`.

Mission: find out why every attempt failed, and run a corrected `backup`
Job to completion. Keep the name `backup`.

Done when: `kubectl -n lab-job-backoff get job backup` shows a completion
of 1/1.
