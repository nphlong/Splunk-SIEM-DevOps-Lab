output "network_name" {
  description = "Shared Docker bridge network used by the C1/C11 containers."
  value       = docker_network.splunk.name
}

output "container_names" {
  description = "Docker container names keyed by lab node."
  value       = { for name, container in docker_container.splunk : name => container.name }
}

output "published_ports" {
  description = "Host-published UI and management ports keyed by lab node."
  value = {
    for name, container in docker_container.splunk : name => [
      for port in container.ports : {
        internal = port.internal
        external = port.external
        protocol = port.protocol
      }
    ]
  }
}

output "search_head_ui_ports" {
  description = "Host ports that publish each standalone search head UI (container port 8000)."
  value = {
    for name, node in local.nodes : name => node.ui_host_port
    if node.lab_role == "search_head"
  }
}

output "search_head_management_ports" {
  description = "Host ports that publish each standalone search head management port (container port 8089)."
  value = {
    for name, node in local.nodes : name => node.mgmt_host_port
    if node.lab_role == "search_head"
  }
}

output "cluster_manager_ports" {
  description = "Host ports that publish the Cluster Manager / License Manager UI and management ports."
  value = {
    ui         = local.nodes["splunk-cm"].ui_host_port
    management = local.nodes["splunk-cm"].mgmt_host_port
  }
}

output "indexer_receiving_port" {
  description = "Splunk-to-Splunk receiving port used by indexer peers on the Docker network."
  value       = 9997
}

output "license_file_mounted" {
  description = "Whether a local splunk.lic file is mounted on the Cluster Manager / License Manager."
  value       = local.license_present
}
