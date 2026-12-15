terraform {
  required_version = ">= 1.6.0, < 2.0.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
  }


}

provider "google" {
  project = var.project_id
  region  = var.region
}


resource "google_service_account" "app" {
  account_id   = var.service_account_id
  display_name = "Assignment demo application"
  description  = "Runtime identity of the demo app"
}

resource "google_project_iam_member" "app_runtime" {
  for_each = toset(var.app_service_account_roles)

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.app.email}"
}


resource "google_secret_manager_secret" "app_config" {
  secret_id = "${var.name_prefix}-app-app-config"
  labels    = var.labels

  replication {
    auto {}
  }
}

resource "google_secret_manager_secret_iam_member" "app_secret_accessor" {
  secret_id = google_secret_manager_secret.app_config.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.app.email}"
}

resource "google_compute_network" "app" {
  name                    = "${var.name_prefix}-vpc"
  auto_create_subnetworks = false
}
resource "google_compute_subnetwork" "app" {
  name                     = "${var.name_prefix}-subnet"
  region                   = var.region
  network                  = google_compute_network.app.id
  ip_cidr_range            = var.subnet_cidr
  private_ip_google_access = true

  log_config {
    aggregation_interval = "INTERVAL_5_MIN"
    flow_sampling        = 0.5
    metadata             = "INCLUDE_ALL_METADATA"
  }
}

resource "google_compute_firewall" "app_ingress" {
  count = length(var.allowed_source_ranges) > 0 ? 1 : 0

  name          = "${var.name_prefix}-allow-app"
  network       = google_compute_network.app.name
  direction     = "INGRESS"
  priority      = 1000
  source_ranges = var.allowed_source_ranges
  target_tags   = [var.name_prefix]

  allow {
    protocol = "tcp"
    ports    = [tostring(var.app_port)]
  }

  log_config {
    metadata = "INCLUDE_ALL_METADATA"
  }
}


resource "google_compute_firewall" "iap_ssh" {
  count = var.enable_iap_ssh ? 1 : 0

  name          = "${var.name_prefix}-allow-iap_ssh"
  network       = google_compute_network.app.name
  direction     = "INGRESS"
  priority      = 1000
  source_ranges = ["35.235.240.0/20"]
  target_tags   = [var.name_prefix]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  log_config {
    metadata = "INCLUDE_ALL_METADATA"
  }
}

resource "google_compute_firewall" "deny_all-ingress" {
  name          = "${var.name_prefix}-deny-all-ingress"
  network       = google_compute_network.app.name
  direction     = "INGRESS"
  priority      = 65534
  source_ranges = ["0.0.0.0/0"]

  deny {
    protocol = "all"
  }

  log_config {
    metadata = "INCLUDE_ALL_METADATA"
  }
}

