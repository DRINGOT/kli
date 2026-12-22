#!/usr/bin/env bash
# Cluster-level undo: the ClusterRole and its binding outlive the namespace.
kubectl --context kind-kli-lab delete clusterrolebinding lab-node-watcher --ignore-not-found >/dev/null 2>&1
kubectl --context kind-kli-lab delete clusterrole lab-node-watcher --ignore-not-found >/dev/null 2>&1
exit 0
