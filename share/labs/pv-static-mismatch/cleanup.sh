#!/usr/bin/env bash
# Cluster-level undo: the PersistentVolume outlives the scenario namespace.
NS="${LAB_NS:-lab-pv-static-mismatch}"
kubectl --context kind-kli-lab delete pv "$NS-archive" --ignore-not-found --wait=false >/dev/null 2>&1
exit 0
