# Variables for step 1. Values are set in terraform.tfvars (settings),
# connection.auto.tfvars (Proxmox API) and vms.auto.tfvars (the VM list); all
# three are loaded automatically. Passwords come from TF_VAR_proxmox_password and
# TF_VAR_admin_password, or from the git-ignored secrets.auto.tfvars.

# --- Proxmox connection ---

variable "proxmox_endpoint" {
  description = "Proxmox VE API URL, e.g. https://pve.example.com:8006/"
  type        = string
}

variable "proxmox_username" {
  description = "Proxmox login, including the realm"
  type        = string
  default     = "root@pam"
}

variable "proxmox_password" {
  description = "Password of the Proxmox login; set it with: export TF_VAR_proxmox_password='...'"
  type        = string
  sensitive   = true
}

variable "proxmox_insecure" {
  description = "Skip TLS certificate verification (needed for self-signed certificates)"
  type        = bool
  default     = false
}

# --- Placement ---

variable "node_name" {
  description = "Proxmox node the new VMs are created on"
  type        = string
}

variable "datastore_id" {
  description = "Storage for the VM disks and the cloud-init drive"
  type        = string
}

variable "pool_id" {
  description = "Resource pool for the VMs (null = none)"
  type        = string
  default     = null
}

# --- Template ---

variable "template_vmid" {
  description = "VM ID of the Windows Server template to clone"
  type        = number
}

variable "template_node_name" {
  description = "Node the template lives on"
  type        = string
}

# --- VM list ---

# The checks below stop a plan before anything is created if the list has a mistake
variable "vm_groups" {
  description = "Groups of VMs sharing one size; cpus, memory_gb and disks_gb fall back to the defaults"
  type = map(object({
    cpus      = optional(number)
    memory_gb = optional(number)
    disks_gb  = optional(list(number), [])
    vms       = map(string) # name => IP
  }))

  validation {
    condition     = alltrue(flatten([for g in values(var.vm_groups) : [for name in keys(g.vms) : length(name) <= 15]]))
    error_message = "VM names must be 15 characters or fewer (Windows computer name limit)."
  }

  validation {
    condition     = alltrue(flatten([for g in values(var.vm_groups) : [for ip in values(g.vms) : can(cidrhost("${ip}/32", 0))]]))
    error_message = "Every VM needs a valid IPv4 address."
  }

  validation {
    condition = (
      length(distinct(flatten([for g in values(var.vm_groups) : values(g.vms)]))) ==
      length(flatten([for g in values(var.vm_groups) : values(g.vms)]))
    )
    error_message = "Two VMs have the same IP address."
  }

  validation {
    condition = (
      length(distinct(flatten([for g in values(var.vm_groups) : keys(g.vms)]))) ==
      length(flatten([for g in values(var.vm_groups) : keys(g.vms)]))
    )
    error_message = "The same VM name is listed in more than one group."
  }

  validation {
    condition     = alltrue([for g in values(var.vm_groups) : length(g.disks_gb) <= 3])
    error_message = "disks_gb can list at most 3 sizes: OS disk, data disk 1, data disk 2."
  }
}

# --- VM settings ---

variable "cpus" {
  description = "Default number of vCPU cores"
  type        = number
}

variable "memory_gb" {
  description = "Default memory in GB"
  type        = number
}

variable "start_vms" {
  description = "Start the VMs after creating them (false = leave them off)"
  type        = bool
  default     = false
}

# --- Network (used by the cloud-init drive) ---

variable "bridge_name" {
  description = "Proxmox bridge to connect the VM to"
  type        = string
  default     = "vmbr0"
}

variable "vlan_id" {
  description = "VLAN tag on the NIC (null = untagged)"
  type        = number
  default     = null
}

variable "prefix_length" {
  description = "Subnet prefix length, e.g. 24 for 255.255.255.0"
  type        = number
}

variable "gateway" {
  description = "Default gateway"
  type        = string
}

variable "dns_primary" {
  description = "Primary DNS server"
  type        = string
}

variable "dns_secondary" {
  description = "Secondary DNS server"
  type        = string
}

variable "dns_domain" {
  description = "DNS search domain"
  type        = string
  default     = null
}

# --- Windows local admin (set by Cloudbase-Init) ---

variable "admin_username" {
  description = "Local administrator account name"
  type        = string
  default     = "Administrator"
}

variable "admin_password" {
  description = "Local administrator password; set it with: export TF_VAR_admin_password='...'"
  type        = string
  sensitive   = true
}
