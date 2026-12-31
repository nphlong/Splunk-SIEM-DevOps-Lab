locals {
  # Official SVA C1/C11: clustered single site. Search heads stay standalone (SHC is C3/C13).
  # Terraform starts generic Splunk containers. Ansible assigns cluster roles later.
  nodes = {
    splunk-cm = {
      hostname       = "splunk-cm"
      lab_role       = "cluster_manager_license_manager"
      ui_host_port   = 8000
      mgmt_host_port = 8089
    }
    idx01 = {
      hostname       = "idx01"
      lab_role       = "indexer"
      ui_host_port   = null
      mgmt_host_port = null
    }
    idx02 = {
      hostname       = "idx02"
      lab_role       = "indexer"
      ui_host_port   = null
      mgmt_host_port = null
    }
    idx03 = {
      hostname       = "idx03"
      lab_role       = "indexer"
      ui_host_port   = null
      mgmt_host_port = null
    }
    sh01 = {
      hostname       = "sh01"
      lab_role       = "search_head"
      ui_host_port   = 8001
      mgmt_host_port = 8090
    }
    sh02 = {
      hostname       = "sh02"
      lab_role       = "search_head"
      ui_host_port   = 8002
      mgmt_host_port = 8091
    }
    sh03 = {
      hostname       = "sh03"
      lab_role       = "search_head"
      ui_host_port   = 8003
      mgmt_host_port = 8092
    }
  }

  default_license_file = abspath("${path.module}/../../ansible/roles/splunk_license_manager/files/splunk.lic")
  license_file         = var.license_file_path != "" ? abspath(var.license_file_path) : local.default_license_file
  license_present      = fileexists(local.license_file)

  common_env = [
    "SPLUNK_PASSWORD=${var.splunk_admin_password}",
    "SPLUNK_START_ARGS=--accept-license",
    "SPLUNK_GENERAL_TERMS=--accept-sgt-current-at-splunk-com",
  ]
}

resource "docker_image" "splunk" {
  name         = var.splunk_image
  platform     = "linux/amd64"
  keep_locally = true
}

resource "docker_network" "splunk" {
  name   = var.network_name
  driver = "bridge"
}

resource "docker_volume" "etc" {
  for_each = local.nodes
  name     = "${each.key}-etc"
}

resource "docker_volume" "var" {
  for_each = local.nodes
  name     = "${each.key}-var"
}

resource "docker_container" "splunk" {
  for_each = local.nodes

  name     = each.key
  hostname = each.value.hostname
  image    = docker_image.splunk.image_id
  restart  = "unless-stopped"

  env = concat(
    local.common_env,
    each.key == "splunk-cm" && local.license_present ? ["SPLUNK_LICENSE_URI=/tmp/license/splunk.lic"] : [],
  )

  labels {
    label = "splunk.lab.role"
    value = each.value.lab_role
  }

  networks_advanced {
    name    = docker_network.splunk.name
    aliases = [each.value.hostname]
  }

  volumes {
    volume_name    = docker_volume.etc[each.key].name
    container_path = "/opt/splunk/etc"
  }

  volumes {
    volume_name    = docker_volume.var[each.key].name
    container_path = "/opt/splunk/var"
  }

  dynamic "volumes" {
    for_each = each.key == "splunk-cm" && local.license_present ? [local.license_file] : []
    content {
      host_path      = volumes.value
      container_path = "/tmp/license/splunk.lic"
      read_only      = true
    }
  }

  dynamic "ports" {
    for_each = each.value.ui_host_port == null ? [] : [each.value.ui_host_port]
    content {
      internal = 8000
      external = ports.value
      protocol = "tcp"
    }
  }

  dynamic "ports" {
    for_each = each.value.mgmt_host_port == null ? [] : [each.value.mgmt_host_port]
    content {
      internal = 8089
      external = ports.value
      protocol = "tcp"
    }
  }

  ulimit {
    name = "nofile"
    soft = 65536
    hard = 65536
  }

  ulimit {
    name = "nproc"
    soft = 16384
    hard = 16384
  }
}
