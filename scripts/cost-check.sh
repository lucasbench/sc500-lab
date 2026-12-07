#!/usr/bin/env bash
# What exists, what is costing money right now.
set -euo pipefail

echo "=== Lab resource groups ==="
az group list --tag lab=sc500 --query "[].{Name:name, Location:location}" -o table

echo; echo "=== Resources in those groups ==="
for rg in $(az group list --tag lab=sc500 --query "[].name" -o tsv); do
  echo "--- $rg ---"
  az resource list -g "$rg" --query "[].{Name:name, Type:type}" -o table
done

echo; echo "=== Running VMs (billing now) ==="
az vm list -d --query "[?powerState=='VM running'].{Name:name, RG:resourceGroup, Size:hardwareProfile.vmSize}" -o table

echo; echo "=== Always-on expensive resources ==="
az resource list --resource-type Microsoft.Network/azureFirewalls --query "[].{Name:name, RG:resourceGroup}" -o table
az resource list --resource-type Microsoft.Network/bastionHosts  --query "[].{Name:name, RG:resourceGroup}" -o table
az resource list --resource-type Microsoft.Network/virtualNetworkGateways --query "[].{Name:name, RG:resourceGroup}" -o table

echo; echo "=== Defender plans set to Standard (billable, survive teardown) ==="
az security pricing list --query "value[?pricingTier=='Standard'].{Plan:name}" -o table
