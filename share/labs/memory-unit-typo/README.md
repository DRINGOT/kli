# Container never starts: 128m is not 128Mi

The `thumbs` Deployment in namespace `lab-memory-unit-typo` was given a
memory limit of "128m" in a review. Its container never runs, and the
manifest was accepted without any complaint.

Mission: find out why, and give the container the 128 mebibytes that
were meant.

Done when: `kubectl -n lab-memory-unit-typo get deployment thumbs` shows 1/1.
