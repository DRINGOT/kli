# Authentication failed: the Secret is encoded twice

The `reports` Deployment in namespace `lab-secret-base64` reads its
database password from the Secret `db`. The app says the password is
wrong, yet the team swears they "put the right password, base64-encoded".
The password is `s3cret`.

Mission: fix the Secret so the app gets the right password.

Done when: `kubectl -n lab-secret-base64 get deployment reports` shows 1/1.
