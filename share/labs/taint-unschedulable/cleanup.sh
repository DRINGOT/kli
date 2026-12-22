#!/usr/bin/env bash
# Cluster-level undo: the taint outlives the scenario namespace.
kubectl --context kind-kli-lab taint nodes --all kli-lab/maintenance- >/dev/null 2>&1
exit 0
