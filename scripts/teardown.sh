#!/usr/bin/env bash
# Delete lab resource groups, then clean up what they leave behind.
set -euo pipefail

groups=$(az group list --tag lab=sc500 --query "[].name" -o tsv)
if [ -z "$groups" ]; then
  echo "No tagged lab resource groups."
else
  echo "About to DELETE:"; echo "$groups"
  read -r -p "Type DELETE to confirm: " c
  [ "$c" = "DELETE" ] || { echo "Aborted."; exit 1; }

  # Locks block deletion - Lab 5 creates one on purpose.
  for rg in $groups; do
    for lid in $(az lock list -g "$rg" --query "[].id" -o tsv 2>/dev/null || true); do
      echo "Removing lock $lid"; az lock delete --ids "$lid"
    done
  done

  for rg in $groups; do echo "Deleting $rg"; az group delete -n "$rg" --yes --no-wait; done
fi

cat <<'NOTE'

Resource groups are deleting. These are NOT covered - handle them yourself:

  Defender plans (per-subscription, billable):
      az security pricing list --query "value[?pricingTier=='Standard'].name" -o tsv
      az security pricing create -n <PlanName> --tier free

  Security Copilot capacity (hourly until deleted): delete in the Copilot portal.

  Soft-deleted Key Vaults (if you enabled purge protection, these CANNOT be purged
  until the retention window expires):
      az keyvault list-deleted -o table
      az keyvault purge --name <vault>      # fails if purge protection was on

  Orphaned public IPs / disks outside the tagged groups:
      az network public-ip list --query "[?ipConfiguration==null].{N:name,RG:resourceGroup}" -o table
      az disk list --query "[?diskState=='Unattached'].{N:name,RG:resourceGroup}" -o table
NOTE
