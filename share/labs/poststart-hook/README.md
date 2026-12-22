# Restart loop: the postStart hook fails

The `agent` Deployment in namespace `lab-poststart-hook` registers itself
with a postStart hook. Its container is killed right after every start,
and the app logs show nothing wrong.

Mission: find what kills the container, and fix the hook. Keep the hook:
the registration script is shipped in the ConfigMap `agent-scripts`.

Done when: `kubectl -n lab-poststart-hook get deployment agent` shows 1/1.
