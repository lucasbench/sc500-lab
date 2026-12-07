# SC-500 Lab as Code

Private study lab for the SC-500 exam, plus a deliberately weak **scan target**
for testing the ai-readiness Azure checks. Nothing here runs by itself: every
deploy script runs `what-if` first and asks before changing anything.

- `docs/LAB_SETUP.md`: the runbook (free labs first, budget, cost traps, lab order).
- `scan-target/`: weak-on-purpose resources + expected findings + a checker
  (see `scan-target/README.md`).

Infrastructure-as-code lab environment for **SC-500: Implementing End-to-End
Security Controls for Cloud and AI Workloads**. Every resource is deployed
hardened by default, so the templates double as a reference for the exam's
configuration questions.

> **Status: unvalidated.** These templates were authored without access to Azure
> tooling. The bash and JSON are syntax-checked; the Bicep is not compiled and
> no deployment has been run. Treat this as a reviewed first draft:
> `az bicep build` and `what-if` before you deploy anything. Expect to fix an
> API version or a property name.

## What is scriptable, and what is not

| Area | Tool | Notes |
|---|---|---|
| Key Vault, storage, SQL, networking, VMs, Bastion, Firewall | **Bicep / Terraform** | Fully declarative |
| Azure Policy definitions, assignments, remediation | **CLI / Bicep** | Fully scriptable |
| Resource locks | **CLI / Bicep** | Fully scriptable |
| Defender plan enablement | **CLI** | `az security pricing create` |
| Sentinel workspace, DCRs, analytics rules | **Bicep / CLI** | Fully scriptable |
| Conditional Access policies | **Graph PowerShell / REST** | Not Bicep - see `entra/` |
| PIM eligible assignments | **Graph PowerShell** | Settings (approval, duration) are fiddly via API |
| Entra users, groups, app registrations | **Graph PowerShell** | Fully scriptable |
| **Subscription creation** | **Portal only** | Requires payment details |
| **Applied Skills assessments** | **Portal only** | Microsoft-hosted sandbox |
| Purview DSPM for AI, Security Copilot setup | Mostly portal | Limited API surface |

Rule of thumb: anything under Azure Resource Manager is code. Anything under
Microsoft Entra is Graph API. Anything involving money or a Microsoft-hosted
sandbox is clicks.

## Layout

```
bicep/
  main.bicep              Subscription-scope orchestrator
  main.bicepparam         Lab parameters
  modules/
    network.bicep         VNet, subnets, private DNS zones + VNet links
    keyvault.bicep        RBAC data plane, no public access, PE, diagnostics
    storage.bicep         Shared key off, public blob off, TLS 1.2, PE
    loganalytics.bicep    Workspace with lab-appropriate retention
policy/
  kv-diagnostics-rule.json    Custom policy rule (Ch.3.1)
  kv-diagnostics-params.json  Parameterised effect + workspace
  deploy-policy.sh            Audit -> deploy -> remediate workflow
scan-target/
  main.bicep, weak.bicep  Deliberately weak resources (one per scanner check)
  expected-findings.json  Which ai-readiness finding each one should trigger
  check_scan.py           Compares a real scan with that list
  deploy.sh               what-if, confirm, deploy
docs/
  LAB_SETUP.md            Runbook: tiers, budget, cost traps, lab order
entra/
  Deploy-ConditionalAccess.ps1  Report-only phishing-resistant MFA policy
  Deploy-PimEligibility.ps1     Eligible (not active) role assignment
scripts/
  deploy.sh      what-if, confirm, deploy
  cost-check.sh  what exists and what is billing
  pause.sh       deallocate VMs between sessions
  teardown.sh    delete tagged groups, then the leftovers it cannot
.github/workflows/
  validate.yml   Compiles all Bicep on every push; what-if only once the
                 workload identity federation variables are set (no secrets)
```

## Quick start

```bash
az login
az account set --subscription "<your-sub>"

# 1. Foundation (what-if runs first, nothing deploys without confirmation)
./scripts/deploy.sh

# 2. Custom policy: audit first
WS=$(az monitor log-analytics workspace show -g rg-sc500-lab -n law-sc500 --query id -o tsv)
./policy/deploy-policy.sh "<subscriptionId>" "$WS"

# 3. Once audit results look right, switch to deploy + remediate
STEP3=1 ./policy/deploy-policy.sh "<subscriptionId>" "$WS"

# 4. Entra labs (no Azure subscription needed)
pwsh ./entra/Deploy-ConditionalAccess.ps1
pwsh ./entra/Deploy-PimEligibility.ps1 -UserPrincipalName test@yourtenant.onmicrosoft.com

# 5. Always, before you stop
./scripts/cost-check.sh
./scripts/teardown.sh
```

## Deliberate lab choices

**Purge protection defaults to `false`.** True is the hardened, exam-correct
setting and is required for customer-managed keys - but it is irreversible and
leaves a soft-deleted vault that cannot be purged for the retention window.
Flip it to true once, deliberately, with a name you do not mind losing.

**`allowSharedKeyAccess` defaults to `false`.** This forces Entra ID
authentication on the storage data plane and will break tools that expect
account keys. That breakage is the lesson: it is why `Storage Account
Contributor` can otherwise read blobs via keys despite having no `DataActions`.

**`privateEndpointNetworkPolicies` is `Disabled`** on the PE subnet, the normal
working configuration. Set it to `Enabled` to lab the behaviour where NSG and
UDR rules do apply to private endpoint traffic.

## Cost warnings

| Resource | Cost | Guard |
|---|---|---|
| Azure Firewall | ~$1.25/hr regardless of traffic | Deploy, test, delete same session |
| Bastion | Hourly | Delete after the lab |
| Defender plans | Per-subscription, **survive teardown** | Set back to `free` |
| Log Analytics retention | After free tier | Delete workspace |
| Security Copilot SCUs | Hourly from provisioning | Delete capacity |

`teardown.sh` prints the cleanup commands for everything it cannot delete itself.

## Free before paid

Six labs need no Azure subscription at all: the Microsoft **Applied Skills**
assessments (free, official, and they award a credential), Learn module
exercises that use the free sandbox, and the Entra-only Conditional Access and
PIM labs in `entra/` under a P2 trial. Do those first.
