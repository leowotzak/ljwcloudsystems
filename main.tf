locals {
  services = toset(concat([
    "compute.googleapis.com",
    "iap.googleapis.com",
    "storage.googleapis.com",
  ], var.extra_services))
}

# ------------------------------------------------------- sandbox project

resource "google_project" "this" {
  project_id      = var.project_id
  name            = var.project_name
  org_id          = var.org_id
  billing_account = var.billing_account

  # Delete the default VPC (and its wide-open firewall rules) right after creation.
  auto_create_network = false

  # Refuse `terraform destroy` on the project. Set to "DELETE" if you really mean it.
  deletion_policy = "PREVENT"
}

resource "google_project_service" "this" {
  for_each = local.services

  project            = google_project.this.project_id
  service            = each.value
  disable_on_destroy = false
}

# --------------------------------------------------------------- network

resource "google_compute_network" "main" {
  project                 = google_project.this.project_id
  name                    = "main"
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"

  depends_on = [google_project_service.this]
}

resource "google_compute_subnetwork" "main" {
  project       = google_project.this.project_id
  name          = "main-${var.region}"
  region        = var.region
  network       = google_compute_network.main.id
  ip_cidr_range = var.subnet_cidr

  # Lets VMs without public IPs reach Google APIs (Storage, Artifact Registry, ...).
  private_ip_google_access = true
}

# The network denies all ingress by default; this opens SSH to IAP only.
resource "google_compute_firewall" "allow_iap_ssh" {
  project   = google_project.this.project_id
  name      = "allow-iap-ssh"
  network   = google_compute_network.main.id
  direction = "INGRESS"

  source_ranges = ["35.235.240.0/20"] # Google's IAP TCP forwarding range

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

# Optional: outbound internet for private VMs.
resource "google_compute_router" "nat" {
  count = var.enable_nat ? 1 : 0

  project = google_project.this.project_id
  name    = "nat-router-${var.region}"
  region  = var.region
  network = google_compute_network.main.id
}

resource "google_compute_router_nat" "nat" {
  count = var.enable_nat ? 1 : 0

  project                            = google_project.this.project_id
  name                               = "nat-${var.region}"
  region                             = var.region
  router                             = google_compute_router.nat[0].name
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# ---------------------------------------------------------- VM access

# SSH logins use IAM identities instead of SSH keys stored in metadata.
resource "google_compute_project_metadata_item" "oslogin" {
  project = google_project.this.project_id
  key     = "enable-oslogin"
  value   = "TRUE"

  depends_on = [google_project_service.this]
}

resource "google_project_iam_member" "iap_tunnel" {
  for_each = toset(var.ssh_members)

  project = google_project.this.project_id
  role    = "roles/iap.tunnelResourceAccessor"
  member  = each.value
}

resource "google_project_iam_member" "os_login" {
  for_each = toset(var.ssh_members)

  project = google_project.this.project_id
  role    = "roles/compute.osAdminLogin"
  member  = each.value
}
