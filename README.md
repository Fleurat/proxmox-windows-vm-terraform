# Windows Server VMs on Proxmox VE with Terraform

![Terraform](https://img.shields.io/badge/Terraform-%E2%89%A51.7-7B42BC?logo=terraform&logoColor=white)
![Proxmox VE](https://img.shields.io/badge/Proxmox%20VE-bpg%2Fproxmox-E57000?logo=proxmox&logoColor=white)
![Windows Server](https://img.shields.io/badge/Windows%20Server-2022%20%7C%202025-0078D4?logo=windows&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-green)

Deploy batches of Windows Server VMs on Proxmox VE from one short VM list: each VM
gets its own size, static IP and admin account, with cloud-init settings cleaned up
afterwards. Built as a safe, repeatable two-step workflow that can never touch VMs from
earlier batches.

> Companion project for VMware Cloud Director:
> [vcd-windows-vm-terraform](https://github.com/Fleurat/vcd-windows-vm-terraform)

## Highlights

- **One VM list for everything.** VMs are grouped by size; changing one line resizes a
  whole group. The same file feeds both steps.
- **Validated before anything is created.** Plans stop on names longer than 15
  characters, invalid IPs, duplicate names or IPs, and too many disk sizes.
- **Full clones with resized disks.** OS and data disks can be grown per group.
- **Windows configured through cloud-init.** Static IP, gateway, DNS and the local admin
  account reach Windows through Cloudbase-Init on first boot.
- **Secrets cleaned up.** Step 2 removes the cloud-init drive, so the admin password and
  network settings don't stay in the VM's config.
- **Safe by design.** `prevent_destroy`, a powered-off check, `ignore_changes` on
  everything step 2 doesn't own, and `terraform state rm` after each run.
- **No secrets in the repo.** Passwords come from environment variables or a git-ignored
  file.

## How it works

```mermaid
flowchart LR
    A[vms.auto.tfvars<br/>VM groups, names, IPs] --> B
    subgraph B[Step 1: deploy]
        B1[Full clone of the template] --> B2[CPU, RAM, disk sizes]
        B2 --> B3[Cloud-init drive:<br/>IP, DNS, admin user]
    end
    B --> C[Windows first boot<br/>Cloudbase-Init applies settings]
    C --> D[VMs powered off]
    D --> E
    subgraph E[Step 2: finish]
        E1[Import VMs by name] --> E2[Remove cloud-init drive]
        E2 --> E3[Set OS type]
    end
    A --> E
```

After each step, `terraform state rm` makes Terraform forget the VMs. A later run can
only create new VMs; it can never change or delete ones deployed before.

## Requirements

- Terraform 1.7 or newer (for `import` blocks with `for_each`)
- Proxmox VE with an account that can clone VMs (default: `root@pam`)
- A Windows Server template VM with:
  - [Cloudbase-Init](https://cloudbase.it/cloudbase-init/) installed, and the template
    generalized with sysprep
  - the QEMU guest agent and VirtIO drivers
  - an OS disk on `scsi0` and data disks on `scsi1` and `scsi2`

## Project structure

```
step1-deploy-vms/
  step1.tf                    provider, login check and the VM resource
  variables.tf                variables and validation rules for the VM list
  terraform.tfvars            storage, template, network, default sizes
  connection.auto.tfvars      Proxmox API URL, user and node (shared with step 2)
  vms.auto.tfvars             the VM list (shared with step 2)
  outputs.tf                  name, IP and VM ID of each VM, plus the Proxmox version
  secrets.auto.tfvars.example optional password file (copy and fill in; git-ignored)
step2-guestos-win2025/
  step2.tf                    looks up VMs by name, imports them, removes cloud-init
  variables.tf
  terraform.tfvars            power_on setting
  connection.auto.tfvars      link to step 1's file
  vms.auto.tfvars             link to step 1's file
  secrets.auto.tfvars.example
```

The two `*.auto.tfvars` links in step 2 keep the VM list and connection in one place.
On Windows, clone with `git clone -c core.symlinks=true` (with Developer Mode on), or
copy the two files into step 2.

## Quick start

1. Fill in your values (everything in the repo is an example):
   - `step1-deploy-vms/connection.auto.tfvars`: API URL, user, node
   - `step1-deploy-vms/terraform.tfvars`: storage, template ID, network
   - `step1-deploy-vms/vms.auto.tfvars`: the VMs to create
2. Set the passwords in your shell:
   ```bash
   export TF_VAR_proxmox_password='...'
   export TF_VAR_admin_password='...'
   ```
3. Deploy (one VM at a time):
   ```bash
   cd step1-deploy-vms
   terraform init
   terraform plan
   terraform apply -parallelism=1 -auto-approve && terraform state rm 'proxmox_virtual_environment_vm.step1'
   ```
4. Start the VMs (or set `start_vms = true`), let Windows finish first boot setup, then
   shut them down.
5. Finish:
   ```bash
   cd ../step2-guestos-win2025
   terraform init
   terraform apply -auto-approve && terraform state rm 'proxmox_virtual_environment_vm.step2'
   ```

For the next batch, replace the VMs in `vms.auto.tfvars` with new ones.

## The VM list

```hcl
vm_groups = {
  "WEB" = {
    cpus      = 4
    memory_gb = 8
    disks_gb  = [100, 20, 20] # OS, data 1, data 2 (sizes can only grow)
    vms = {
      "APP-WEB-01" = "192.168.20.21"
      "APP-WEB-02" = "192.168.20.22"
    }
  }
}
```

`cpus`, `memory_gb` and `disks_gb` are optional; leave them out to use the defaults from
`terraform.tfvars` and the template's disk sizes.

## Design decisions

| Decision | Why |
|---|---|
| Two steps instead of one | The cloud-init drive must stay until Windows has read it on first boot; removing it is a separate change once the VMs are off. |
| `terraform state rm` after each run | Deployed servers are long-lived. Forgetting them means no later plan can ever modify or destroy them. |
| Step 2 imports by VM name | Proxmox assigns VM IDs; step 2 looks them up by name, and fails clearly if a name is missing or not unique. |
| `ignore_changes` on most attributes | Step 2 owns only the OS type, power state and cloud-init drive; everything else stays exactly as deployed. |
| Precondition: VM must be stopped | Config changes are refused on running VMs, instead of forcing a power-off. |
| `-parallelism=1` | Clones run one at a time, which avoids template lock conflicts and storage load spikes. |

## License

[MIT](LICENSE)
