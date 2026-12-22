# Job that never starts: suspended

In namespace `lab-job-suspended`, the `import` Job was created an hour ago.
It has no pod, no failure, and has not completed.

Mission: find out why it does nothing, and let it run to completion.

Done when: `kubectl -n lab-job-suspended get job import` shows a completion of 1/1.
