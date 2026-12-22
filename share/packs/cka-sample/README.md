# cka-sample: example KLI scenario pack

Install it with `kli lab install <path-to-this-directory>` (or a git URL),
then `kli lab list` and `kli lab start cka-sample/<scenario>`.

## Pack format

    pack.conf                 name=, version=, description=, scenarios= (optional)
    <scenario>/scenario.conf  title=, domain=, difficulty=
    <scenario>/setup.sh       breaks something in namespace $LAB_NS
    <scenario>/check.sh       exit 0 when the scenario is solved
    <scenario>/cleanup.sh     optional: undo cluster-level changes
    <scenario>/README.md      the mission
    <scenario>/hints.md       progressive hints separated by a line `---`
    <scenario>/solution.md    the fix, as fenced bash blocks

Names (pack and scenarios) use lowercase letters, digits and `-`. Without
`scenarios=`, every sub-directory with a `setup.sh` is a scenario.

Scripts receive `KUBECONFIG` (the dedicated lab kubeconfig), `LAB_NS`
(`lab-<pack>-<scenario>`, already created), `LAB_ID` and `LAB_CONTEXT`
(`kind-kli-lab`). Always pass `--context kind-kli-lab` to kubectl: a script
run by mistake outside the lab then fails instead of touching another cluster.
