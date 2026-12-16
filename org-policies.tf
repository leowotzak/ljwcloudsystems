# Organization policies: guardrails applied to every project in the org.
#
# Google already enforces these on new orgs ("secure by default"), so they
# are not repeated here:
#   iam.disableServiceAccountKeyCreation
#   iam.disableServiceAccountKeyUpload
#   iam.automaticIamGrantsForDefaultServiceAccounts
#   storage.uniformBucketLevelAccess
#   compute.restrictProtocolForwardingCreationForTypes

# Org Policy API calls need a quota project with the API enabled: the admin project.
# Uses the variable rather than google_project.admin so the value is known at plan time.
provider "google" {
  alias                 = "org"
  region                = var.region
  billing_project       = var.admin_project_id
  user_project_override = true
}

resource "google_organization_iam_member" "policy_admin" {
  org_id = var.org_id
  role   = "roles/orgpolicy.policyAdmin"
  member = var.org_admin_member
}

locals {
  # Constraints that are simply switched on.
  enforced_constraints = toset([
    "compute.skipDefaultNetworkCreation", # no open default VPC in new projects
    "storage.publicAccessPrevention",     # buckets can never be made public
    "compute.requireOsLogin",             # SSH access follows IAM on every VM
    "compute.disableSerialPortAccess",    # no interactive serial console
  ])
}

resource "google_org_policy_policy" "enforce" {
  provider = google.org
  for_each = local.enforced_constraints

  name   = "organizations/${var.org_id}/policies/${each.value}"
  parent = "organizations/${var.org_id}"

  spec {
    rules {
      enforce = "TRUE"
    }
  }

  depends_on = [google_organization_iam_member.policy_admin, google_project_service.admin]
}

# VMs can't have public IPs; SSH goes through IAP instead.
resource "google_org_policy_policy" "no_vm_external_ip" {
  provider = google.org

  name   = "organizations/${var.org_id}/policies/compute.vmExternalIpAccess"
  parent = "organizations/${var.org_id}"

  spec {
    rules {
      deny_all = "TRUE"
    }
  }

  depends_on = [google_organization_iam_member.policy_admin, google_project_service.admin]
}

# Resources may only be created in the regions listed in var.allowed_locations.
resource "google_org_policy_policy" "resource_locations" {
  provider = google.org

  name   = "organizations/${var.org_id}/policies/gcp.resourceLocations"
  parent = "organizations/${var.org_id}"

  spec {
    rules {
      values {
        allowed_values = var.allowed_locations
      }
    }
  }

  depends_on = [google_organization_iam_member.policy_admin, google_project_service.admin]
}
