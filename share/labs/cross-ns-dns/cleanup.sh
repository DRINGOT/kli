#!/usr/bin/env bash
# The inventory namespace outlives the scenario namespace.
NS="${LAB_NS:-lab-cross-ns-dns}"
kubectl --context kind-kli-lab delete namespace "$NS-inventory" --ignore-not-found --wait=false >/dev/null 2>&1
exit 0
