output "admin_project_id" {
  value = google_project.admin.project_id
}

output "project_id" {
  value = google_project.this.project_id
}

output "network" {
  value = google_compute_network.main.self_link
}

output "subnet" {
  value = google_compute_subnetwork.main.self_link
}

output "tfstate_bucket" {
  value = google_storage_bucket.state.name
}
