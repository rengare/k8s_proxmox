locals {
  control_node = {
    "k3s-control-1" = {
      vm_id  = var.vm_id_base
      ip     = var.control_plane_ip
      role   = "control"
      cores  = var.control_plane_cores
      memory = var.control_plane_memory_mb
    }
  }

  worker_nodes = {
    for i, ip in var.worker_ips :
    "k3s-worker-${i + 1}" => {
      vm_id  = var.vm_id_base + i + 1
      ip     = ip
      role   = "worker"
      cores  = var.worker_cores
      memory = var.worker_memory_mb
    }
  }

  cluster_nodes = merge(local.control_node, local.worker_nodes)
}

data "external" "template_check" {
  program = [
    "bash",
    "-lc",
    "curl -fsk -K <(printf 'header = \"Authorization: PVEAPIToken=%s\"\\n' \"$TF_VAR_proxmox_token\") \"${var.proxmox_endpoint}/api2/json/nodes/${var.proxmox_node}/qemu/${var.vm_template_id}/config\" >/dev/null && printf '{\"exists\":\"true\"}' || printf '{\"exists\":\"false\"}'"
  ]
}

locals {
  create_template_now = var.create_vm_template && data.external.template_check.result.exists == "false"
}

resource "proxmox_virtual_environment_download_file" "ubuntu_cloud_image" {
  count = local.create_template_now ? 1 : 0

  node_name    = var.proxmox_node
  datastore_id = var.template_image_storage
  content_type = "iso"
  file_name    = var.template_image_file_name
  url          = var.template_image_url
  overwrite    = false
}

resource "proxmox_virtual_environment_vm" "template" {
  count = local.create_template_now ? 1 : 0

  node_name = var.proxmox_node
  vm_id     = var.vm_template_id
  name      = var.vm_template_name
  tags      = ["template", "cloudinit", "tofu"]
  started   = false
  template  = true

  cpu {
    cores = var.template_cores
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = var.template_memory
  }

  disk {
    datastore_id = var.vm_storage
    file_id      = proxmox_virtual_environment_download_file.ubuntu_cloud_image[0].id
    interface    = "scsi0"
    iothread     = true
    discard      = "on"
    size         = 20
  }

  initialization {
    datastore_id = var.vm_storage
    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }
  }
}

resource "proxmox_virtual_environment_vm" "k3s" {
  for_each = local.cluster_nodes

  node_name = var.proxmox_node
  vm_id     = each.value.vm_id
  name      = each.key
  tags      = ["k3s", each.value.role, "tofu"]

  clone {
    vm_id = local.create_template_now ? proxmox_virtual_environment_vm.template[0].vm_id : var.vm_template_id
  }

  agent {
    enabled = var.enable_qemu_agent
  }

  cpu {
    cores = each.value.cores
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = each.value.memory
  }

  disk {
    datastore_id = var.vm_storage
    interface    = "scsi0"
    size         = lookup(each.value, "disk_gb", var.default_disk_gb)
    iothread     = true
    discard      = "on"
  }

  network_device {
    bridge = var.vm_bridge
  }

  initialization {
    datastore_id = var.vm_storage
    user_account {
      username = var.vm_user
      keys     = [var.ssh_public_key]
    }

    ip_config {
      ipv4 {
        address = "${each.value.ip}/${var.network_cidr}"
        gateway = var.gateway
      }
    }

    dns {
      servers = [var.dns_server]
    }
  }
}
