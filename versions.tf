terraform {
  required_version = ">= 1.6"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }

  # State is local to start with. After the first apply, switch to the
  # GCS bucket this config creates — see README.md, "Move state to GCS".
  # The bucket name lives in backend.hcl (gitignored), not here.
  # backend "gcs" {}
}

provider "google" {
  region = var.region
}
