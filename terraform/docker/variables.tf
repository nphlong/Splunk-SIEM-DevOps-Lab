variable "splunk_admin_password" {
  description = "Admin password for every Splunk container. Set in terraform.tfvars or TF_VAR_splunk_admin_password. Never commit the real value."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.splunk_admin_password) >= 8
    error_message = "splunk_admin_password must be at least 8 characters."
  }
}

variable "splunk_image" {
  description = "Pinned Splunk Enterprise image. The digest matches splunk/splunk:10.9.0.3."
  type        = string
  default     = "splunk/splunk:10.9.0.3@sha256:7a74b769f3c2c740bc2ab9a712612770cf96df3288598cae514e9497420d498c"
}

variable "docker_host" {
  description = "Docker daemon socket or endpoint used by the Docker provider."
  type        = string
  default     = "unix:///var/run/docker.sock"
}

variable "network_name" {
  description = "User-defined Docker bridge network shared by the C1/C11 containers."
  type        = string
  default     = "splunk-c1-c11"
}

variable "license_file_path" {
  description = "Optional local Splunk license. When the file exists it is mounted on the Cluster Manager / License Manager. When absent, containers stay on the trial license. Never commit the license file."
  type        = string
  default     = ""
}
