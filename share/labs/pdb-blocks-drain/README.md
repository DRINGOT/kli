# Drain blocked: PodDisruptionBudget allows no disruption

Node maintenance is planned tonight, and the platform team reports that a
dry run of the drain hangs on the `web` pods of namespace
`lab-pdb-blocks-drain`: every eviction is refused.

Mission: find what refuses the evictions, and fix it so that one `web` pod
at a time may be evicted. Keep 2 replicas and keep a budget.

Done when: `kubectl -n lab-pdb-blocks-drain get pdb` shows at least 1
under ALLOWED DISRUPTIONS.
