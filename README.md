# ljwcloudsystems: GCP foundation

Terraform for a small, locked-down Google Cloud setup: an organization with guardrails,
an admin project that holds Terraform state, and a sandbox project for workloads.

```
Organization
├── Org policies             org-policies.tf   apply to every project
├── Admin project            admin.tf          Terraform state + org-level tooling
│     └── <admin>-tfstate    (versioned bucket)
└── Sandbox project          main.tf           workloads
      └── VPC "main" → subnet → IAP-only SSH (+ optional Cloud NAT)
```

## What it sets up

**Admin project** (`admin.tf`)
- Holds Terraform state and org-level tooling only, so deleting a workload project can't
  take the state with it.
- State bucket with versioning (last 10 versions kept), no public access, and `prevent_destroy`.
- Also the quota project that org policy API calls are billed to.

**Sandbox project** (`main.tf`)
- Default VPC removed (`auto_create_network = false`).
- Custom VPC `main` with one subnet and Private Google Access.
- The only inbound rule allows SSH from IAP (`35.235.240.0/20`); OS Login is on, so SSH access
  is controlled by IAM.
- Optional Cloud NAT (`enable_nat`), off by default because it costs about $30 a month.

**Org policies** (`org-policies.tf`)

| Policy | Effect |
|---|---|
| `compute.skipDefaultNetworkCreation` | New projects get no default VPC |
| `storage.publicAccessPrevention` | Buckets can't be made public |
| `compute.requireOsLogin` | Every VM uses OS Login |
| `compute.disableSerialPortAccess` | No interactive serial console |
| `compute.vmExternalIpAccess` | VMs can't have public IPs |
| `gcp.resourceLocations` | Resources only in `allowed_locations` (default `in:us-locations`) |

New organizations already enforce Google's "secure by default" policies (no service account
keys, uniform bucket-level access, and others), so they aren't repeated here.

Both projects have `deletion_policy = "PREVENT"`, so `terraform destroy` won't delete them.

## Files

| File | Purpose | Committed |
|---|---|---|
| `versions.tf` | Terraform and provider versions, state backend, default provider | Yes |
| `variables.tf` | Input declarations | Yes |
| `admin.tf` | Admin project, its APIs, state bucket | Yes |
| `main.tf` | Sandbox project, network, SSH access | Yes |
| `org-policies.tf` | Org Policy Administrator grant, org policies | Yes |
| `outputs.tf` | Values printed after apply | Yes |
| `terraform.tfvars` | Your real inputs | No |
| `backend.hcl` | Your state bucket name | No |
| `terraform.tfstate*` | Local state (before migrating to GCS) | No |

## Prerequisites

- Terraform 1.6 or newer and the `gcloud` CLI.
- A Google Cloud organization. New accounts that sign up with a Gmail address get one
  automatically (a "standalone organization"); otherwise use Cloud Identity or Workspace.
- Organization Administrator, Project Creator, and Billing Account User on the org and
  billing account.

## First run

```sh
gcloud auth application-default login
gcloud organizations list                     # copy the organization ID
gcloud billing accounts list                  # copy the billing account ID
# create terraform.tfvars with the required inputs (see Inputs below)
terraform init
```

The org policy provider bills its API calls to the admin project, so that project must exist
before the rest can be planned. Apply in two steps:

```sh
terraform apply -target=google_project_service.admin   # 1. admin project and its APIs
terraform apply                                        # 2. everything else
```

The first full apply may fail with "permission denied" on the org policies: the new Org Policy
Administrator grant can take a minute or two to take effect. Wait and apply again.

## Move state to GCS

After the first full apply:

1. Create `backend.hcl`, with `bucket` set to the `tfstate_bucket` output:
   ```hcl
   bucket = "<admin_project_id>-tfstate"
   prefix = "bootstrap"
   ```
2. Uncomment `backend "gcs" {}` in `versions.tf`.
3. Run `terraform init -backend-config=backend.hcl -migrate-state` and answer `yes`.
4. Check `terraform state list` works, then delete the local `terraform.tfstate*` files.

## Inputs

| Variable | Required | Default | Description |
|---|---|---|---|
| `org_id` | Yes | | Numeric organization ID |
| `billing_account` | Yes | | Billing account ID (`XXXXXX-XXXXXX-XXXXXX`) |
| `org_admin_member` | Yes | | Principal granted Org Policy Administrator, e.g. `user:you@example.com` |
| `admin_project_id` | Yes | | Globally unique ID for the admin project |
| `project_id` | Yes | | Globally unique ID for the sandbox project |
| `project_name` | No | `Sandbox` | Sandbox display name |
| `region` | No | `us-central1` | Region for the subnet and state bucket |
| `subnet_cidr` | No | `10.10.0.0/20` | Subnet IP range |
| `allowed_locations` | No | `["in:us-locations"]` | Values for the resource locations policy |
| `enable_nat` | No | `false` | Create Cloud NAT for outbound internet |
| `ssh_members` | No | `[]` | Principals allowed to SSH through IAP (project owners already can) |
| `extra_services` | No | `[]` | Extra APIs to enable on the sandbox project |

## SSH to a VM

Create VMs in the `main` subnet with no external IP (the org policy requires this), then:

```sh
gcloud compute ssh VM_NAME --zone ZONE --tunnel-through-iap --project PROJECT_ID
```

## Troubleshooting

- **"quota project" errors:** `gcloud auth application-default set-quota-project <admin_project_id>`.
- **Project ID "already exists":** project IDs are unique across all of Google Cloud; choose another.
- **Project missing from the console picker:** check the "All" tab, and that the browser is
  signed in to the same account as `gcloud`.
- **Private VMs can't reach the internet** (`apt`, `pip`): expected without NAT. They can still
  reach Google APIs. Set `enable_nat = true` if you need it.
- **Tearing down:** remove `prevent_destroy` from the state bucket and set
  `deletion_policy = "DELETE"` on the projects first. Do it deliberately.
