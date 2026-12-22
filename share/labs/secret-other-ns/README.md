# CreateContainerConfigError: Secret in another namespace

The `mailer` Deployment in namespace `lab-secret-other-ns` reads the Secret
`smtp-credentials`. The security team says the Secret exists, in their
namespace `lab-secret-other-ns-vault`. The pod never starts.

Mission: make the pod start. Copy the credentials, do not retype them.

Done when: `kubectl -n lab-secret-other-ns get deployment mailer` shows 1/1.
