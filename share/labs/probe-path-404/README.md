# Pod never Ready: health path returns 404

In namespace `lab-probe-path-404`, the `site` pod is Running but never
Ready. The app serves its pages at `/`, and only there.

Mission: make the pod Ready. Keep an HTTP readiness probe.

Done when: `kubectl -n lab-probe-path-404 get deployment site` shows 1/1.
