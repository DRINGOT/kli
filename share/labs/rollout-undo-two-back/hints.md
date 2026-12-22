`kubectl rollout history deployment/web` lists the revisions with their
change cause. `--revision=<n>` shows the template of one.
---
`rollout undo` goes back one revision: from 3 to 2. Revision 2 is the bad
release itself.
---
`kubectl rollout undo deployment/web --to-revision=1`.
