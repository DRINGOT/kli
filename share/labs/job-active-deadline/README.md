# Job failed: DeadlineExceeded

In namespace `lab-job-active-deadline`, the `reindex` Job is Failed. Its
pod did not crash: its logs stop in the middle of the work. A reindex
takes about 8 seconds.

Mission: find what stopped the Job, and run a corrected `reindex` Job to
completion. Keep a deadline, with a sensible value.

Done when: `kubectl -n lab-job-active-deadline get job reindex` shows a
completion of 1/1.
