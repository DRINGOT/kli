# No pod created: unknown PriorityClass

The `indexer` Deployment in namespace `lab-priorityclass-missing` was
copied from a cluster that defines custom priorities. Here it shows 0/1
and has no pod.

Mission: find out why no pod is created, and run it at the default
priority. Do not create cluster-wide objects.

Done when: `kubectl -n lab-priorityclass-missing get deployment indexer` shows 1/1.
