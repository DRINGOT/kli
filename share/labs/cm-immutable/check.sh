#!/usr/bin/env bash
# Solved when checkout is Ready and reads its flags from an immutable ConfigMap.
set -uo pipefail
NS="${LAB_NS:-lab-cm-immutable}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
cm=$(k get deployment checkout -o 'jsonpath={.spec.template.spec.containers[0].envFrom[0].configMapRef.name}' 2>/dev/null)
if [[ -z "$cm" || "$(k get configmap "$cm" -o 'jsonpath={.immutable}' 2>/dev/null)" != true ]]; then
    echo "deployment/checkout must read its flags from an immutable ConfigMap"
    exit 1
fi
if k rollout status deployment/checkout --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/checkout has no Ready pod yet"
exit 1
