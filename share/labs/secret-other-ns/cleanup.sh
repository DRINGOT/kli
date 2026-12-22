#!/usr/bin/env bash
# The vault namespace outlives the scenario namespace.
NS="${LAB_NS:-lab-secret-other-ns}"
kubectl --context kind-kli-lab delete namespace "$NS-vault" --ignore-not-found --wait=false >/dev/null 2>&1
exit 0
