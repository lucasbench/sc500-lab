#!/usr/bin/env bash
# Deallocate VMs between sessions. Compute stops billing; disks still charge.
set -euo pipefail
for rg in $(az group list --tag lab=sc500 --query "[].name" -o tsv); do
  for vm in $(az vm list -g "$rg" --query "[].name" -o tsv); do
    echo "Deallocating $vm ($rg)"
    az vm deallocate -g "$rg" -n "$vm" --no-wait
  done
done
echo "Deallocation started."
