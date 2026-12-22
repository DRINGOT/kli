#!/usr/bin/env bash
# Cluster-level undo: the cordon outlives the scenario namespace.
kubectl --context kind-kli-lab uncordon -l kubernetes.io/os=linux >/dev/null 2>&1
exit 0
