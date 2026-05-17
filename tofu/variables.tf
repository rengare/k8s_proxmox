variable "proxmox_endpoint" {
  description = "Proxmox API endpoint"
  type        = string
}

variable "proxmox_token" {
  description = "Proxmox API token"
  type        = string
  sensitive   = true
}

variable "proxmox_insecure" {
  description = "Skip TLS validation for Proxmox endpoint"
  type        = bool
  default     = true
}

variable "proxmox_node" {
  description = "Proxmox node where VMs are created"
  type        = string
  default     = "pve"
}

variable "vm_template_id" {
  description = "Source VM template ID (cloud-init ready)"
  type        = number
}

variable "create_vm_template" {
  description = "Create a cloud-init template automatically when true"
  type        = bool
  default     = true
}

variable "vm_template_name" {
  description = "Name for the auto-created cloud-init template"
  type        = string
  default     = "ubuntu-24-04-cloudinit-template"
}

variable "template_image_url" {
  description = "Cloud image URL used to build the VM template"
  type        = string
  default     = "https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"
}

variable "template_image_file_name" {
  description = "Filename for the downloaded cloud image"
  type        = string
  default     = "noble-server-cloudimg-amd64.img"
}

variable "template_image_storage" {
  description = "Datastore used to download the cloud image"
  type        = string
  default     = "local"
}

variable "template_cores" {
  description = "CPU cores for the template base VM"
  type        = number
  default     = 2
}

variable "template_memory" {
  description = "Memory (MB) for the template base VM"
  type        = number
  default     = 2048
}

variable "vm_storage" {
  description = "Storage target for VM disks"
  type        = string
  default     = "data_pool"
}

variable "vm_bridge" {
  description = "Bridge for VM network interface"
  type        = string
  default     = "vmbr0"
}

variable "ssh_public_key" {
  description = "SSH public key for VM login"
  type        = string
}

variable "vm_user" {
  description = "Default cloud-init user"
  type        = string
  default     = "ubuntu"
}

variable "default_disk_gb" {
  description = "Default disk size in GB for cluster VMs"
  type        = number
  default     = 60
}

variable "enable_qemu_agent" {
  description = "Enable QEMU guest agent in VMs"
  type        = bool
  default     = false
}

variable "control_plane_ip" {
  description = "Control-plane static IP"
  type        = string
  default     = "192.168.8.210"
}

variable "worker_ips" {
  description = "List of worker static IPs"
  type        = list(string)
  default     = ["192.168.8.211", "192.168.8.212"]
}

variable "vm_id_base" {
  description = "Base VMID for cluster nodes"
  type        = number
  default     = 8210
}

variable "control_plane_cores" {
  description = "Control-plane vCPU cores"
  type        = number
  default     = 2
}

variable "control_plane_memory_mb" {
  description = "Control-plane memory in MB"
  type        = number
  default     = 4096
}

variable "worker_cores" {
  description = "Worker vCPU cores"
  type        = number
  default     = 4
}

variable "worker_memory_mb" {
  description = "Worker memory in MB"
  type        = number
  default     = 8192
}

variable "network_cidr" {
  description = "Network prefix length"
  type        = number
  default     = 24
}

variable "gateway" {
  description = "Default gateway"
  type        = string
  default     = "192.168.8.1"
}

variable "dns_server" {
  description = "DNS nameserver"
  type        = string
  default     = "192.168.8.1"
}
