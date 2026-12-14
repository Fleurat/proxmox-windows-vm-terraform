# Step 2: finish the VMs created by ../step1-deploy-vms.
#
# What it does for every VM in the shared list (vms.auto.tfvars):
#   - removes the cloud-init drive, so the admin password and network settings
#     handed over in step 1 no longer sit in the VM's config
#   - sets the guest OS type (default "win11": Windows 11 / Server 2022 / 2025)
# Nothing else on the VMs is changed (see ignore_changes below).
#
# Run it only after every VM has finished Windows setup and is powered off;
# a VM that is still on stops the run before anything is changed.
#
# How to run (from this folder):
#   terraform apply -auto-approve && terraform state rm 'proxmox_virtual_environment_vm.step2'
#     the import block adopts the existing VMs; state rm forgets them afterwards
#
# Files in this folder:
#   step2.tf                  this file
#   variables.tf              variable definitions
#   terraform.tfvars          power_on setting
#   connection.auto.tfvars    link to ../step1-deploy-vms/connection.auto.tfvars
#   vms.auto.tfvars           link to ../step1-deploy-vms/vms.auto.tfvars (same VM list)
#   secrets.auto.tfvars       optional, git-ignored: Proxmox password (see the .example file)

terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.66"
    }
  }
}

# Connection to Proxmox VE (same as step 1)
provider "proxmox" {
  endpoint = var.proxmox_endpoint
  username = var.proxmox_username
  password = var.proxmox_password
  insecure = var.proxmox_insecure
}

locals {
  # Every VM name from step 1's groups
  vm_names = toset(flatten([for g in values(var.vm_groups) : keys(g.vms)]))
}

# Look up each VM by name to get its VM ID and current power state
data "proxmox_virtual_environment_vms" "current" {
  for_each = local.vm_names

  node_name = var.node_name

  filter {
    name   = "name"
    values = [each.key]
  }
}

locals {
  # name => { vm_id, status }; fails clearly if a VM is missing or the name is not unique
  vm_info = {
    for name, d in data.proxmox_virtual_environment_vms.current : name => {
      vm_id  = one(d.vms).vm_id
      status = one(d.vms).status
    }
  }
}

# Bring the existing VMs into this folder's state (import ID: node/vm-id)
import {
  for_each = local.vm_names

  to = proxmox_virtual_environment_vm.step2[each.key]
  id = "${var.node_name}/${local.vm_info[each.key].vm_id}"
}

# One entry per existing VM; only the settings below are changed
resource "proxmox_virtual_environment_vm" "step2" {
  for_each = local.vm_names

  name      = each.key
  node_name = var.node_name
  vm_id     = local.vm_info[each.key].vm_id
  started   = var.power_on # leave off, or start the VM after the change

  operating_system {
    type = var.os_type # guest OS type shown in Proxmox
  }

  # No initialization block on purpose: that removes the cloud-init drive that
  # step 1 attached (and the admin password stored on it).

  lifecycle {
    # Refuse any plan that would delete or replace a VM
    prevent_destroy = true

    # Changing the config needs the VM off; refuse instead of a hard power-off
    precondition {
      condition     = local.vm_info[each.key].status == "stopped"
      error_message = "${each.key} is still running. Wait for it to shut down after first boot setup, then run again."
    }

    # Only os_type, started and the cloud-init drive are managed here;
    # leave every other setting exactly as the VM has it
    ignore_changes = [
      clone, name, pool_id, tags, description,
      cpu, memory, disk, network_device, agent,
      bios, machine, scsi_hardware, boot_order, vga, tablet_device,
      stop_on_destroy, timeout_clone, timeout_create, timeout_migrate,
      timeout_reboot, timeout_shutdown_vm, timeout_start_vm, timeout_stop_vm,
    ]
  }
}
