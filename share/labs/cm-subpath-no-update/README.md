# ConfigMap updated, file unchanged: subPath

In namespace `lab-cm-subpath-no-update`, the `banner` pods wait for the
feature file `/etc/banner/feature` to say `enabled`. The ConfigMap
`banner-config` was switched to `enabled` a while ago; mounted ConfigMaps
are supposed to update by themselves. The file in the pods still says
`disabled`.

Mission: get the new value into the pods. Do not change the ConfigMap.

Done when: `kubectl -n lab-cm-subpath-no-update get deployment banner` shows 2/2.
