# CronJob that never fires: impossible schedule

In namespace `lab-cronjob-schedule-never`, the `cleanup` CronJob is not
suspended and has never run. It should run every 5 minutes.

Mission: fix the schedule to every 5 minutes, and run it once now.

Done when: the schedule of `cleanup` is `*/5 * * * *` and a Job created
from it has completed (`kubectl -n lab-cronjob-schedule-never get jobs`).
