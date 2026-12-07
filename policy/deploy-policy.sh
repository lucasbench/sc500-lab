#!/usr/bin/env bash
# Lab 9: custom policy -> audit first -> switch to deploy -> remediate.
# Usage: ./deploy-policy.sh <subscriptionId> <workspaceResourceId>
set -euo pipefail

SUB="${1:?subscription id required}"
WS="${2:?log analytics workspace resource id required}"
DEF="require-kv-alllogs"
ASSIGN="kv-alllogs"
SCOPE="/subscriptions/${SUB}"
HERE="$(cd "$(dirname "$0")" && pwd)"

echo "==> 1. Create/update the definition"
az policy definition create \
  --name "$DEF" \
  --display-name "Production Key Vaults must send allLogs to the approved workspace" \
  --description "SC-500 lab. Audit first, then DeployIfNotExists." \
  --rules  "@${HERE}/kv-diagnostics-rule.json" \
  --params "@${HERE}/kv-diagnostics-params.json" \
  --mode Indexed \
  --subscription "$SUB"

echo "==> 2. Assign as AuditIfNotExists (no identity needed yet)"
az policy assignment create \
  --name "$ASSIGN" \
  --display-name "KV allLogs (audit)" \
  --policy "$DEF" \
  --scope "$SCOPE" \
  --params "{\"effect\":{\"value\":\"AuditIfNotExists\"},\"logAnalyticsWorkspaceId\":{\"value\":\"${WS}\"}}"

cat <<'NOTE'

Audit assignment created.

Evaluation is not instant. Wait, or force a scan:
    az policy state trigger-scan --subscription <sub>

Check compliance:
    az policy state summarize --subscription <sub>

A resource that does not appear is not necessarily compliant - it may be out of
scope, still evaluating, or blocked by permissions.

When ready, re-run this script with STEP3=1 to switch to DeployIfNotExists.
NOTE

if [ "${STEP3:-0}" != "1" ]; then exit 0; fi

echo "==> 3. Recreate assignment as DeployIfNotExists with a managed identity"
az policy assignment delete --name "$ASSIGN" --scope "$SCOPE" || true

az policy assignment create \
  --name "$ASSIGN" \
  --display-name "KV allLogs (deploy)" \
  --policy "$DEF" \
  --scope "$SCOPE" \
  --mi-system-assigned \
  --location eastus \
  --role "Log Analytics Contributor" \
  --identity-scope "$SCOPE" \
  --params "{\"effect\":{\"value\":\"DeployIfNotExists\"},\"logAnalyticsWorkspaceId\":{\"value\":\"${WS}\"}}"

echo "==> 4. Remediate EXISTING resources (policy alone never fixes them)"
PAID=$(az policy assignment show --name "$ASSIGN" --scope "$SCOPE" --query id -o tsv)
az policy remediation create \
  --name "${ASSIGN}-remediate" \
  --policy-assignment "$PAID" \
  --resource-discovery-mode ReEvaluateCompliance \
  --subscription "$SUB"

echo "Done. Watch it with: az policy remediation list --subscription $SUB -o table"
