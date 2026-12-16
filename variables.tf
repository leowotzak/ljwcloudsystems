variable "billing_account" {
  description = "Billing account ID (XXXXXX-XXXXXX-XXXXXX). Find it with: gcloud billing accounts list"
  type        = string
}

variable "org_id" {
  description = "Numeric organization ID to create the project in. Find it with: gcloud organizations list"
  type        = string
}

variable "org_admin_member" {
  description = "Principal that administers the org, e.g. \"user:you@gmail.com\". Gets Organization Policy Administrator."
  type        = string
}

variable "allowed_locations" {
  description = "Values for the gcp.resourceLocations org policy."
  type        = list(string)
  default     = ["in:us-locations"]
}

variable "admin_project_id" {
  description = "Globally unique ID for the admin project, which holds Terraform state and org-level tooling."
  type        = string
}

variable "project_id" {
  description = "Sandbox project. Globally unique project ID: 6-30 chars, lowercase letters, digits, hyphens."
  type        = string
}

variable "project_name" {
  description = "Human-readable project name."
  type        = string
  default     = "Sandbox"
}

variable "region" {
  description = "Default region for the subnet and other regional resources."
  type        = string
  default     = "us-central1"
}

variable "subnet_cidr" {
  description = "Primary IP range of the subnet."
  type        = string
  default     = "10.10.0.0/20"
}

variable "enable_nat" {
  description = "Create Cloud NAT so VMs without public IPs can reach the internet. Costs roughly $30+/month, so it is off by default."
  type        = bool
  default     = false
}

variable "ssh_members" {
  description = "Principals allowed to SSH to VMs through IAP, e.g. [\"user:you@gmail.com\"]. Project owners already can."
  type        = list(string)
  default     = []
}

variable "extra_services" {
  description = "Additional APIs to enable, e.g. [\"run.googleapis.com\"]."
  type        = list(string)
  default     = []
}
