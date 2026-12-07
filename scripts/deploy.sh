#!/usr/bin/env bash
# Deploy the SC-500 lab foundation. Always what-if first.
set -euo pipefail
LOC="${LOC:-eastus}"
cd "$(dirname "$0")/.."

echo "==> Validating templates"
az bicep build --file bicep/main.bicep --stdout > /dev/null
echo "    syntax OK"

echo "==> What-if (nothing is deployed yet)"
az deployment sub what-if -l "$LOC" -f bicep/main.bicep -p bicep/main.bicepparam

read -r -p "Proceed with deployment? [y/N] " go
[ "$go" = "y" ] || { echo "Aborted."; exit 0; }

az deployment sub create -l "$LOC" -f bicep/main.bicep -p bicep/main.bicepparam -n "sc500-$(date +%Y%m%d-%H%M%S)"
echo "Done. Run scripts/cost-check.sh to see what is now running."
