#!/usr/bin/env bash
# Deploy the DELIBERATELY WEAK scan target. What-if first; nothing deploys without "y".
# Tear it down the same day: ./scripts/teardown.sh (it finds the lab=sc500 tag).
set -euo pipefail
LOC="${LOC:-eastus}"
cd "$(dirname "$0")/.."

echo "Subscription: $(az account show --query '{name:name, id:id}' -o tsv)"
echo "This creates insecure resources on purpose. Use a lab subscription with no real data."

echo "==> Validating template"
az bicep build --file scan-target/main.bicep --stdout > /dev/null

echo "==> What-if (nothing is deployed yet)"
az deployment sub what-if -l "$LOC" -f scan-target/main.bicep

read -r -p "Deploy the weak scan target? [y/N] " go
[ "$go" = "y" ] || { echo "Aborted."; exit 0; }

az deployment sub create -l "$LOC" -f scan-target/main.bicep -n "sc500-scantarget-$(date +%Y%m%d-%H%M%S)"
cat <<'NOTE'

Deployed. Next:
  1. Scan it from the ai-readiness folder:
       .venv\Scripts\python.exe -m aiready scan --tenant <tenant> --client-id <app id> --azure
  2. Check the result:
       .venv\Scripts\python.exe <sc500-lab>\scan-target\check_scan.py --aiready . --snapshot snapshots\<date>.json
  3. Tear down today: ./scripts/teardown.sh
NOTE
