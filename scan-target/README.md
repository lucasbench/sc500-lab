# Scan target: a deliberately weak lab for testing ai-readiness

**Insecure on purpose. Deploy only in a lab subscription with no real data, and
tear it down the same day.**

`main.bicep` / `weak.bicep` create one resource group, `rg-sc500-scantarget`,
tagged `lab=sc500`. Each weak setting maps to one Azure finding in the
ai-readiness scanner; `expected-findings.json` lists them, and `check_scan.py`
compares a real scan against that list.

| Resource | Weak on purpose | Expected finding |
|---|---|---|
| `stweak…` storage | Shared Key on, anonymous blob access allowed, open network, HTTP allowed | AZ-ST-01, 02, 03, 05 |
| `stgood…` storage | Hardened: **negative control**, no finding may name it | none |
| `kvweak…` Key Vault | Access policies, no purge protection, open network, one expired and one never-expiring demo secret | AZ-KV-02, 03, 04, 05, 06 |
| `nsg-weak` | RDP from the internet, SQL port from anywhere (no VM behind it) | AZ-NW-01, 02 |
| `nsg-good` | RDP from one documentation address: **negative control** | none |
| `vnet-scantarget/snet-bare` | Subnet with no NSG | AZ-NW-03 |
| `law-scantarget` | 30-day retention | AZ-LOG-02 |
| `app-weak…` (Free F1) | HTTP allowed, TLS 1.0, plain FTP, publishing passwords, no managed identity | AZ-APP-01, 02, 03, 05, 06 |
| `acrweak…` (optional) | Admin user on | AZ-ACR-01 |
| `oai-weak…` (optional, off) | API keys allowed, open network | AZ-AI-01, 02 |
| `rsv-weak` (optional) | Soft delete off, not immutable | AZ-BK-01, 02 |

The demo secrets get a random value at deploy time (`newGuid()`); nothing secret
is in the repo. There are no VMs, SQL, Firewall, Bastion or Defender plans.

**Cost:** cents for a day. The registry is about $0.17/day; storage, Key Vault,
NSGs, the VNet, the Free App Service plan and an empty Recovery Services vault
are free or close to it. Log Analytics only charges for data it receives.

## Run it

```bash
az login && az account set --subscription "<lab subscription>"
./scan-target/deploy.sh              # what-if, then asks
```

Scan from the ai-readiness folder (it needs the `--azure` setup in its README:
the Azure Service Management permission and the Reader role):

```powershell
.venv\Scripts\python.exe -m aiready scan --tenant <tenant> --client-id <app id> --azure
.venv\Scripts\python.exe C:\Users\miche\sc500-lab\scan-target\check_scan.py --aiready . --snapshot snapshots\<date>.json
```

`PASS` lines are expected findings that appeared; `FAIL` means a check missed a
weak setting (a scanner bug, or Azure refused the weak value: check the
deployment). `may` lines depend on optional resources. Then:

```bash
./scripts/teardown.sh
```

## Status

Not deployed yet. GitHub Actions compiles the Bicep on every push; the
property values haven't been checked against a live deployment, so expect to
adjust one or two (Azure keeps tightening what weak values it accepts).
