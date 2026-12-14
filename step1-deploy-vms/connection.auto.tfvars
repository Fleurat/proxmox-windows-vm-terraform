# Proxmox connection, used by both steps (step 2 has a link to this file).
# Replace the example values with your own.
#
# The password is NOT stored here. Set it in your shell before running Terraform:
#   export TF_VAR_proxmox_password='your-password'
# (or put it in the git-ignored secrets.auto.tfvars; see secrets.auto.tfvars.example)

proxmox_endpoint = "https://pve.example.com:8006/"
proxmox_username = "root@pam"
proxmox_insecure = false # true for Proxmox's default self-signed certificate
node_name        = "pve01"
