# Step 1: deploy Windows Server VMs from a Windows template on Proxmox VE.
#
# What it does for every VM listed in vms.auto.tfvars:
#   - full-clones the template VM with the group's CPU, RAM and disk sizes
#   - connects it to the Proxmox bridge (and VLAN, if set)
#   - hands the fixed IP, gateway, DNS and local admin user to Windows through a
#     cloud-init drive (the template needs Cloudbase-Init installed to read it)
#
# How to run (from this folder):
#   terraform apply -parallelism=1 -auto-approve && terraform state rm 'proxmox_virtual_environment_vm.step1'
#     -parallelism=1   creates the VMs one at a time
#     state rm         makes Terraform forget the VMs afterwards, so a later run
#                      only creates new ones and can never change or delete these
#
# Next: let Windows finish first boot setup, power every VM off, then run
# ../step2-guestos-win2025.
#
# Files in this folder:
#   step1.tf                  this file: provider, locals and the VM resource
#   variables.tf              variable definitions and checks on the VM list
#   terraform.tfvars          placement, template, network and default sizes
#   connection.auto.tfvars    Proxmox API URL, user and node, shared with step 2
#   vms.auto.tfvars           the VM list (names, IPs, sizes), shared with step 2
#   outputs.tf                name, IP and VM ID of each VM created
#   secrets.auto.tfvars       optional, git-ignored: passwords (see the .example file)

terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.66"
    }
  }
}

# Connection to Proxmox VE. The password comes from TF_VAR_proxmox_password
# or the git-ignored secrets.auto.tfvars.
provider "proxmox" {
  endpoint = var.proxmox_endpoint
  username = var.proxmox_username
  password = var.proxmox_password
  insecure = var.proxmox_insecure # true for the default self-signed certificate
}

# Login check (read only): fetching the Proxmox version needs a valid login, so
# 'terraform plan' fails right here with a 401 if the password is wrong.
data "proxmox_version" "login_check" {}

locals {
  # Flatten the groups into one VM list: name => { ip, cpus, memory_gb, disks_gb }
  vms = merge([
    for g in values(var.vm_groups) : {
      for name, ip in g.vms : name => {
        ip        = ip
        cpus      = g.cpus
        memory_gb = g.memory_gb
        disks_gb  = g.disks_gb
      }
    }
  ]...)

  # The template's disks, in the order disks_gb lists their sizes
  template_disks = [
    "scsi0", # OS disk
    "scsi1", # data disk 1
    "scsi2", # data disk 2
  ]
}

# One VM per entry in local.vms: each.key = name, each.value = its settings
resource "proxmox_virtual_environment_vm" "step1" {
  for_each = local.vms

  # VM name in Proxmox and Windows computer name are the same
  name      = each.key
  node_name = var.node_name
  pool_id   = var.pool_id
  tags      = ["windows", "terraform"]

  # Full clone of the template
  clone {
    vm_id        = var.template_vmid
    node_name    = var.template_node_name
    datastore_id = var.datastore_id
    full         = true
  }

  # Size: the group's value, or the default from terraform.tfvars when the group has none
  cpu {
    cores = coalesce(each.value.cpus, var.cpus)
    type  = "host"
  }

  memory {
    dedicated = coalesce(each.value.memory_gb, var.memory_gb) * 1024 # Proxmox wants MB
  }

  # Resize the template's disks when disks_gb gives a size for them
  dynamic "disk" {
    for_each = { for i, size in each.value.disks_gb : i => size }

    content {
      datastore_id = var.datastore_id
      interface    = local.template_disks[disk.key]
      size         = disk.value
      iothread     = true
      discard      = "on"
    }
  }

  # One NIC on the bridge
  network_device {
    bridge  = var.bridge_name
    vlan_id = var.vlan_id
    model   = "virtio"
  }

  agent {
    enabled = true # QEMU guest agent must be installed in the template
  }

  # Windows Server 2022/2025 both use the "win11" OS type in Proxmox
  operating_system {
    type = "win11"
  }

  # Cloud-init drive, read by Cloudbase-Init inside Windows on first boot
  initialization {
    datastore_id = var.datastore_id

    ip_config {
      ipv4 {
        address = "${each.value.ip}/${var.prefix_length}"
        gateway = var.gateway
      }
    }

    dns {
      servers = [var.dns_primary, var.dns_secondary]
      domain  = var.dns_domain
    }

    user_account {
      username = var.admin_username
      password = var.admin_password
    }
  }

  # false = create the VMs powered off and start them yourself;
  # true = start them right away so first boot setup runs
  started = var.start_vms

  # Refuse any plan that would destroy or replace a VM; remove to delete on purpose
  lifecycle {
    prevent_destroy = true
  }
}
