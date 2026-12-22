# Pod never Ready: the probe calls curl

In namespace `lab-probe-missing-binary`, the `status` pod is Running and
serves HTTP on port 8080, but never becomes Ready. The probe was copied
from another team.

Mission: make the pod Ready with a probe that really checks the HTTP
endpoint. Keep an exec probe.

Done when: `kubectl -n lab-probe-missing-binary get deployment status` shows 1/1.
