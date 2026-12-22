# CronJob that never runs: suspended

In namespace `lab-cronjob-suspended`, the `report` CronJob should run every
minute. It has not created a single Job since it was deployed.

Mission: make the CronJob schedule Jobs again, and run one now instead of
waiting for the next minute.

Done when: the CronJob is active again and a Job created from it has
completed (`kubectl -n lab-cronjob-suspended get jobs`).
