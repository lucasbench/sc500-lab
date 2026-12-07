# SC-500 Lab Setup — Runbook

**Principle: spend nothing until you have to.** Three tiers, in order. Only tier 3 costs money.

---

## Tier 1 — Free, no subscription, start today

### 1a. Applied Skills (official, free, credential-bearing)

Scenario-based lab assessments on Microsoft Learn. You get a sandbox environment for the duration, and passing awards a credential you can post on LinkedIn. These are the highest-value free hands-on available.

Mapped to SC-500 domains:

| Applied Skill | SC-500 domain |
|---|---|
| Get started with identities and access using Microsoft Entra | 1 |
| Secure storage for Azure Files and Azure Blob Storage | 2 |
| Configure secure access to your workloads using Azure networking | 2 |
| **Secure AI Solutions in the Cloud** | **3 — do this one** |
| Protect information in Microsoft 365 Copilot by using Microsoft Purview | 3 |
| Secure Azure services and workloads with Defender for Cloud regulatory compliance controls | 4 |
| Get started with cloud security and monitoring tasks | 4 |

Find them at: learn.microsoft.com/credentials/applied-skills/

Suggested order: Entra identities → Secure AI Solutions in the Cloud → Defender for Cloud compliance → networking → storage.

### 1b. Learn module exercises with the free sandbox

Several Learn modules include an exercise that spins up a temporary sandbox subscription at no cost. Useful ones:

- Manage secrets with Azure Key Vault
- Grant access using Azure RBAC
- Enable just-in-time access on virtual machines

Sandbox limits: short lifetime, limited resource types, cannot be resumed. Fine for a single guided exercise, not for building anything multi-step.

### 1c. Entra-only labs in your own tenant

Your existing tenant supports these with no Azure subscription at all. Start a **Microsoft Entra ID P2 trial** (Entra admin center → Identity → Overview → Licenses → trial; 30 days, 100 licenses) and you unlock PIM and Identity Protection.

- **Lab 1 — Conditional Access.** Create a policy requiring phishing-resistant MFA for a test group. Run report-only, read the Insights workbook, then enable. Needs P1.
- **Lab 2 — PIM.** Make a test user eligible for a role with approval and justification required. Activate it, approve it, read the audit entry. Needs P2.
- **Bonus — Access reviews.** Create a review on a group and let it run. Needs P2.

Do these before the P2 trial clock starts running down on things you are not ready to use.

---

## Tier 2 — Microsoft 365 Developer Program

A free E5 developer tenant, renewable while you keep using it. Covers Purview, DSPM for AI, and the Microsoft 365 side of Domain 3 that a personal tenant cannot reach.

Caveat: eligibility rules have tightened over time and it may require an active Visual Studio subscription. Check current terms before relying on it.

---

## Tier 3 — Pay-As-You-Go Azure subscription

Only needed for Domains 2–4 infrastructure labs. **You must create this yourself** — it requires entering payment details, which I cannot do for you.

Azure portal → Subscriptions → Add → Pay-As-You-Go. A prior free trial on the same identity cannot be repeated, so if you have used one, Pay-As-You-Go is the path.

### Set the budget FIRST, before deploying anything

Portal → Cost Management + Billing → Budgets → Add:

- Scope: the subscription
- Reset period: Monthly
- Amount: **$25**
- Alert at **50%**, **80%**, **100%** of budget
- Alert recipient: your email

A budget alert does not stop spending. It emails you. The teardown habit below is what actually controls cost.

### Tagging convention

Tag every lab resource group so teardown is reliable:

```bash
az group create --name rg-sc500-lab01 --location eastus --tags lab=sc500 owner=luca
```

---

## Cost control scripts

### Check what is running

```bash
#!/usr/bin/env bash
# cost-check.sh — what exists and what it is costing
set -euo pipefail

echo "=== Lab resource groups ==="
az group list --tag lab=sc500 --query "[].{Name:name, Location:location}" -o table

echo
echo "=== All resources in lab groups ==="
for rg in $(az group list --tag lab=sc500 --query "[].name" -o tsv); do
  echo "--- $rg ---"
  az resource list -g "$rg" --query "[].{Name:name, Type:type}" -o table
done

echo
echo "=== Running VMs (these cost money right now) ==="
az vm list -d --query "[?powerState=='VM running'].{Name:name, RG:resourceGroup, Size:hardwareProfile.vmSize}" -o table

echo
echo "=== Defender plans currently enabled (standard = billable) ==="
az security pricing list --query "value[?pricingTier=='Standard'].{Plan:name, Tier:pricingTier}" -o table
```

### Pause between sessions

```bash
#!/usr/bin/env bash
# pause.sh — deallocate VMs without deleting them
set -euo pipefail

for rg in $(az group list --tag lab=sc500 --query "[].name" -o tsv); do
  for vm in $(az vm list -g "$rg" --query "[].name" -o tsv); do
    echo "Deallocating $vm in $rg"
    az vm deallocate -g "$rg" -n "$vm" --no-wait
  done
done
echo "Deallocation started. Stopped (deallocated) VMs do not incur compute charges; disks still do."
```

### Teardown

```bash
#!/usr/bin/env bash
# teardown.sh — delete all SC-500 lab resource groups
set -euo pipefail

groups=$(az group list --tag lab=sc500 --query "[].name" -o tsv)
if [ -z "$groups" ]; then echo "Nothing to delete."; exit 0; fi

echo "About to DELETE these resource groups:"; echo "$groups"
read -r -p "Type DELETE to confirm: " confirm
[ "$confirm" = "DELETE" ] || { echo "Aborted."; exit 1; }

for rg in $groups; do
  echo "Deleting $rg"
  az group delete -n "$rg" --yes --no-wait
done
echo "Deletion started. Verify with: az group list --tag lab=sc500 -o table"
```

**Things teardown will NOT remove — check these manually:**

- **Defender for Cloud plans.** Billed per subscription, survive resource deletion. Turn off in Environment settings, or:
  `az security pricing create -n VirtualMachines --tier free`
- **Security Copilot SCU capacity.** Billed hourly until deleted. Delete the capacity resource.
- **Sentinel / Log Analytics workspaces.** Retention charges continue. Delete the workspace.
- **Resource locks.** A Delete lock blocks the teardown. Remove locks first (Lab 5 creates one deliberately).
- **Public IPs and disks** orphaned outside a tagged group.

---

## The expensive traps

| Item | Why it bites | Guard |
|---|---|---|
| Azure Firewall | ~$1.25/hr **whether or not traffic flows** — roughly $30/day left running | Deploy, test, delete same session |
| Bastion | Hourly, Standard/Premium more | Delete after the lab |
| Defender plans | Per-subscription per-resource, survive teardown | Set back to `free` |
| Log Analytics retention | Charges after free tier | Delete workspace |
| VPN Gateway | Hourly | Avoid unless required |
| Security Copilot SCUs | Hourly from provisioning | Delete capacity |

**Lab 8 (hub-and-spoke with Azure Firewall) is the one to be careful with.** Budget a single focused session, and delete it before you close the laptop. Left running for a week it alone would blow past a $25 budget.

---

## Revised lab order

Free first, cheap next, expensive last.

| Order | Lab | Tier | Cost |
|---|---|---|---|
| 1 | Applied Skill: Entra identities | 1 | Free |
| 2 | Entra Conditional Access (report-only) | 1 | Free w/ P1 |
| 3 | Entra PIM with approval | 1 | Free w/ P2 trial |
| 4 | Applied Skill: Secure AI Solutions in the Cloud | 1 | Free |
| 5 | Learn sandbox: Key Vault, RBAC, JIT | 1 | Free |
| 6 | Applied Skill: Defender for Cloud compliance | 1 | Free |
| 7 | Key Vault hardening + private endpoint | 3 | Low |
| 8 | Storage hardening + SAS comparison | 3 | Low |
| 9 | Custom Azure Policy + remediation task | 3 | Free (policy itself) |
| 10 | Resource lock behaviour | 3 | Free |
| 11 | Azure SQL Entra-only + auditing | 3 | Low |
| 12 | Network Watcher diagnostics | 3 | Low |
| 13 | Sentinel workspace + connectors + DCR | 3 | Low, watch retention |
| 14 | Defender CSPM attack paths | 3 | Plan cost |
| 15 | Trusted launch + Bastion | 3 | Medium |
| 16 | Defender for Servers P2 + JIT | 3 | Medium |
| 17 | APIM AI Gateway + Foundry | 3 | Medium |
| 18 | **Hub-and-spoke + Azure Firewall** | 3 | **High — one session only** |

Items 1–6 need no Azure subscription and cost nothing. That is six labs' worth of work you can start immediately.
