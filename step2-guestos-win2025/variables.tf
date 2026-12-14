# Variables for step 2. The connection comes from connection.auto.tfvars and
# vm_groups from vms.auto.tfvars (both shared with step 1); power_on from
# terraform.tfvars; os_type uses its default unless set. The password comes from
# TF_VAR_proxmox_password or the git-ignored secrets.auto.tfvars.

# --- Proxmox connection (shared with step 1) ---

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

variable "node_name" {
  description = "Proxmox node the VMs from step 1 are on"
  type        = string
}

# --- VM list (shared with step 1) ---

variable "vm_groups" {
  description = "VM groups from step 1; only the VM names are used here"
  type        = any
}

# --- Step 2 settings ---

variable "os_type" {
  description = "Proxmox guest OS type (win11 covers Windows 11 / Server 2022 / Server 2025)"
  type        = string
  default     = "win11"
}

variable "power_on" {
  description = "Power the VMs on after the change (false = leave them off)"
  type        = bool
  default     = false
}
