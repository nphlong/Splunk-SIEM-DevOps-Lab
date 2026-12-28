variable "splunk_admin_password" {
  description = "Admin password for all Splunk instances. Set in terraform.tfvars or TF_VAR_splunk_admin_password. Never commit the real value."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.splunk_admin_password) >= 8
    error_message = "splunk_admin_password must be at least 8 characters."
  }
}

variable "splunk_ami_id" {
  description = "Optional override for Splunk Enterprise AMI ID (recommended if marketplace lookup fails)"
  type        = string
  default     = ""
}

variable "admin_cidr" {
  description = "CIDR allowed to reach Bastion SSH (22) and OpenVPN (1194). Use your public IP as x.x.x.x/32."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0))
    error_message = "admin_cidr must be a valid IPv4 CIDR, for example 203.0.113.10/32."
  }
}
