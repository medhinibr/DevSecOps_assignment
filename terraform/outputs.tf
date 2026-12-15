output "app_service_account_email" {
  description = "Email of the application service account."
  value       = google_service_account.app.email
}

output "network_name" {
  description = "Name of the application VPC network."
  value       = google_compute_network.app.name
}

output "subnet_name" {
  description = "Name of the application subnet"
  value       = google_compute_subnetwork.app.name
}

output "app_secret_id" {
  description = "ID of the secret manager secret holding app configuration"
  value       = google_secret_manager_secret.app_config.secret_id
}
output "app_firewall_rule" {
  description = "Name of the app ingress rule or null when no source ranges are allowwed"
  value       = one(google_compute_firewall.app_ingress[*].name)
}