# Pricing tables for `kli cost`

`kli cost` multiplies CPU/memory requests by a unit price taken from
`gke-<region>.tsv`. It is an **estimate**: list prices only, 730 hours per month,
no committed/sustained-use discounts, no cluster management fee, no storage,
network or GPUs.

## Getting real prices

    kli cost --update-prices            # or ctrl+p on the cost screen

This reads the public Cloud Billing catalog (Compute Engine service) with your
gcloud session and writes `<state dir>/pricing/gke-<region>.tsv`: one row per
predefined machine family, on-demand and Spot, per vCPU-hour and per GiB-hour,
in USD, with the API URL and the date on every row. It needs `gcloud` (logged
in), `jq` and `curl`. About 20 s: the catalog has no region filter, so every
page is read.

The Cloud Billing API must be enabled on the project of the cluster (it pays
the request quota). When it is not, kli says so and prints the command;
`--enable-api` (or the cost screen) offers to run `gcloud services enable
cloudbilling.googleapis.com` after a confirmation. It is refused in read-only
mode and written to the audit log.

The `autopilot` row is the Autopilot general-purpose pod price (Kubernetes
Engine service of the catalog; the CPU SKU is per mCPU-hour, multiplied by 1000).

Left out on purpose: custom machine types, sole-tenancy, commitments, GPUs, and
the other Autopilot classes (Balanced, Scale-Out, Arm, Performance). A family the catalog
does not price in the region has no row.

## Shipped state

`gke-europe-west4.tsv` ships with **every price set to `n/a`**.

On 2026-12-16 the official pages below were fetched, but none of them exposes
europe-west4 prices in a form that can be read reliably without a browser (the
tables are rendered client-side per selected region). KLI never invents or
converts a price, so the cells stay `n/a` and `kli cost` prints `n/a` until you
fill the table in.

- https://cloud.google.com/compute/vm-instance-pricing (Compute Engine, per family)
- https://cloud.google.com/compute/all-pricing
- https://cloud.google.com/kubernetes-engine/pricing (Autopilot pod prices)

The official pages list USD. There is no official EUR list price on them: do not
convert with an exchange rate of your own and call it a list price. Use the
`currency` column to say what your numbers are (`USD` from the public pages, or
`EUR` from your own billing export / contract).

## Format

Tab-separated, `#` starts a comment, first non-comment line is the header.

| column | meaning |
| --- | --- |
| `family` | machine family: the part of `node.kubernetes.io/instance-type` before the first `-` (`e2-standard-4` -> `e2`). `autopilot` is used for Autopilot clusters, `default` (optional) for nodes whose family has no row |
| `ondemand_vcpu_hour` | price of one vCPU for one hour, or `n/a` |
| `ondemand_gb_hour` | price of one GB of memory for one hour (GCP bills binary GB: 1 GB = 1024 Mi), or `n/a` |
| `spot_vcpu_hour`, `spot_gb_hour` | same for Spot / preemptible nodes (`cloud.google.com/gke-spot=true` or `cloud.google.com/gke-preemptible=true`) |
| `currency` | ISO code of the values on this row (`USD`, `EUR`), `n/a` when the row has no value. One currency per file: rows in another currency are ignored |
| `source_url` | where the values of this row were read |
| `retrieved` | date they were read (YYYY-MM-DD) |

Each row carries its own source and date; `kli cost` prints them in its disclaimer.

## Filling it in / overriding

Do not edit the shipped file: copy it to your config directory, which wins over it.

    mkdir -p ~/.config/kli/pricing
    cp share/pricing/gke-europe-west4.tsv ~/.config/kli/pricing/

Lookup order: `--pricing FILE`, then `$KLI_CONFIG_DIR/pricing/gke-<region>.tsv`,
then the table downloaded by `--update-prices`, then `share/pricing/gke-<region>.tsv`. The region comes from `--region` or the
`pricing_region` config key (default `europe-west4`). Add a region by creating
`gke-<region>.tsv` with the same header.

## How the estimate is computed

    monthly cost of a pod = (vCPU x vcpu_hour + GB x gb_hour) x 730

- Standard clusters: the quantity is the pod's **requests** (the capacity it
  reserves), priced with the family of the node it runs on. `--usage` prices
  observed usage instead.
- Autopilot bills on requests. Detection is best effort (all node names start
  with `gk3-`); `--autopilot` forces it. The `autopilot` row is then used for
  every pod.
- `WASTE_MONTH` prices `max(request - usage, 0)` and needs metrics-server.
- A workload or namespace with at least one unpriced pod shows `n/a`, never a
  partial sum.
