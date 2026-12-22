# Security

kli runs kubectl with your credentials, against your clusters. A bug that makes it act on the
wrong context, bypass the prod guard or read-only mode, or leak a secret value is a security
issue.

## Reporting

Report it privately through [GitHub security advisories](https://github.com/DRINGOT/kli/security/advisories/new),
not in a public issue. Include the kli version (`kli --version`) and the steps to reproduce.

Fixes go into the latest release only.
