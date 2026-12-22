#!/usr/bin/env bash
# One valid fix labels the nodes: remove that label with the scenario.
kubectl --context kind-kli-lab label nodes --all disktype- >/dev/null 2>&1
exit 0
