# Settings for step 1. Replace the example values with your own.
# The connection is in connection.auto.tfvars, the VM list in vms.auto.tfvars.

# Where the VMs are created
datastore_id = "local-lvm" # storage for disks and the cloud-init drive
pool_id      = null        # or the name of a resource pool

# Template the VMs are cloned from
template_vmid      = 9000    # VM ID of the Windows Server template
template_node_name = "pve01" # node the template is on

# Defaults for any VM group that doesn't set its own
cpus      = 2
memory_gb = 4
start_vms = false

# Network and the static IP settings handed to Windows
bridge_name   = "vmbr0"
vlan_id       = null # e.g. 20 for a tagged VLAN
prefix_length = 24   # 255.255.255.0
gateway       = "192.168.20.1"
dns_primary   = "192.168.20.10"
dns_secondary = "192.168.20.11"
dns_domain    = "example.local"
