variable "splunk_admin_password" {
  description = "The admin password for all Splunk instances"
  type        = string
  sensitive   = true
  default     = "YourSecurePassword123!" # Change this to your actual password
}

variable "splunk_ami_id" {
  description = "Optional override for Splunk Enterprise AMI ID (recommended if marketplace lookup fails)"
  type        = string
  default     = ""
}

variable "vault_version" {
  description = "HashiCorp Vault version to install via Ansible (informational; used in group_vars)"
  type        = string
  default     = "1.17.2"
}

variable "vault_ami_id" {
  description = "Optional override for Vault host AMI ID (defaults to latest Amazon Linux 2023)"
  type        = string
  default     = ""
}