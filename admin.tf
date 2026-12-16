# Admin project: holds Terraform state and org-level tooling only. No workloads.
# Deleting a workload project can then never take the state with it.

locals {
  admin_services = toset([
    "cloudresourcemanager.googleapis.com",
    "orgpolicy.googleapis.com",
    "iam.googleapis.com",
    "serviceusage.googleapis.com",
    "storage.googleapis.com",
  ])
}

resource "google_project" "admin" {
  project_id      = var.admin_project_id
  name            = "Admin"
  org_id          = var.org_id
  billing_account = var.billing_account

  auto_create_network = false
  deletion_policy     = "PREVENT"

  labels = {
    purpose = "terraform-admin"
  }
}

resource "google_project_service" "admin" {
  for_each = local.admin_services

  project            = google_project.admin.project_id
  service            = each.value
  disable_on_destroy = false
}

resource "google_storage_bucket" "state" {
  project  = google_project.admin.project_id
  name     = "${google_project.admin.project_id}-tfstate"
  location = upper(var.region)

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false

  versioning {
    enabled = true
  }

  # Keep the last 10 versions of each state file.
  lifecycle_rule {
    condition {
      num_newer_versions = 10
    }
    action {
      type = "Delete"
    }
  }

  # Losing this bucket means losing track of everything Terraform manages.
  lifecycle {
    prevent_destroy = true
  }

  depends_on = [google_project_service.admin]
}
