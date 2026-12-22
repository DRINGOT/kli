Read the last words of the container: `kubectl logs <pod> --previous`.
---
`Read-only file system`: with `readOnlyRootFilesystem`, only volumes are
writable. The app needs `/tmp`.
---
Mount a writable `emptyDir` volume at `/tmp`: add it to
`spec.template.spec.volumes` and to the container `volumeMounts`
(`kubectl edit deployment renderer`, or a JSON patch).
