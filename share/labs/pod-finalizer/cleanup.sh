#!/usr/bin/env bash
# The finalizer would block the deletion of the scenario namespace.
NS="${LAB_NS:-lab-pod-finalizer}"
kubectl --context kind-kli-lab -n "$NS" patch pod legacy-worker --type=json \
    -p '[{"op":"remove","path":"/metadata/finalizers"}]' >/dev/null 2>&1
exit 0
