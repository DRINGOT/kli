# Drain blocked: the budget is right, the pods are not

In namespace `lab-pdb-unhealthy-pods`, the `web` PodDisruptionBudget
allows one unavailable pod (`maxUnavailable: 1`) out of 2. Still, ALLOWED
DISRUPTIONS is 0 and the node drain planned tonight would hang.

Mission: find out why the budget allows nothing, and fix the real cause.
Do not change the PodDisruptionBudget.

Done when: `kubectl -n lab-pdb-unhealthy-pods get pdb web` shows at least 1
under ALLOWED DISRUPTIONS.
