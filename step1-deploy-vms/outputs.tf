# Printed at the end of terraform apply. Empty after 'terraform state rm',
# because Terraform no longer tracks the VMs then.
output "vms" {
  description = "Each VM's name, IP and Proxmox VM ID"
  value = {
    for name, vm in proxmox_virtual_environment_vm.step1 : name => {
      ip = local.vms[name].ip
      id = vm.vm_id
    }
  }
}

# Proof that the login worked (shown by 'terraform plan' and 'terraform apply')
output "proxmox_version" {
  description = "Proxmox VE version, read with the configured login"
  value       = data.proxmox_version.login_check.version
}
