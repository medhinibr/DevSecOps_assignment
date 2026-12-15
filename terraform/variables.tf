variable "project_id" {
  description = "Sandbox GCP project ID"
  type        = string


  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be a valid GCP project ID "
  }
}
variable "region" {
  description = "Deployment region"
  type        = string
  default     = "us-central1"
}

variable "name_prefix" {
  description = "name_prefix for resource names also used as network tag pf the app"
  type        = string
  default     = "assignment-demo"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be lowercase letters , digits and hyphens"
  }
}

variable "service_account_id" {
  description = "Account ID of application service account"
  type        = string
  default     = "assignment_app"
}

variable "app_service_account_roles" {
  description = "project level roles for the app service account"
  type        = list(string)
  default = [
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
  ]

  validation {
    condition = alltrue([
      for role in var.app_service_account_roles :
      !contains(["roles/owner", "roles/editor"], role) && !endswith(role, ".admin")
    ])
    error_message = "Basic roles and admin roles are not allowed for app service account"
  }
}

variable "subnet_cidr" {
  description = "CIDR range of the application subnet"
  type        = string
  default     = "10.10.0.0/24"

  validation {
    condition     = can(cidrhost(var.subnet_cidr, 0))
    error_message = "subnet_cidr must valid CIDR block"
  }
}

variable "app_port" {
  description = "TCP post the application"
  type        = number
  default     = 5000

  validation {
    condition     = var.app_port >= 1024 && var.app_port <= 65535
    error_message = "app_port must be an unprivileged port (1024-65535)"
  }
}

variable "allowed_source_ranges" {
  description = "CIDR ranges allowed to reach the app port and empty means no inbount access"
  type        = list(string)
  default     = []

  validation {
    condition     = !contains(var.allowed_source_ranges, "0.0.0.0/0") && alltrue([for r in var.allowed_source_ranges : can(cidrhost(r, 0))])
    error_message = "Each entry must be a valid CIDR and 0.0.0.0/0 is not allowed"
  }
}

variable "enable_iap_ssh" {
  description = "Allow SSH only from the identity aware procy range"
  type        = bool
  default     = false
}

variable "labels" {
  description = "labels applied to supported resource"
  type        = map(string)
  default = {
    app = "assignment-demo"
  }
}
