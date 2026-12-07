// SCAN TARGET: deliberately WEAK resources, for testing the ai-readiness Azure checks.
//
// Every weak setting here maps to one finding in scan-target/expected-findings.json.
// The "good" storage account and NSG are negative controls: no finding may name them.
//
// Never deploy this in a subscription that holds real data. Deploy, scan, tear down
// the same day (scripts/teardown.sh finds it by the lab=sc500 tag).
//
//   ./scan-target/deploy.sh                (what-if first, asks before deploying)
targetScope = 'subscription'

param location string = 'eastus'

@maxLength(8)
param namePrefix string = 'sc500'

@description('Basic container registry, about $0.17 a day. Tests AZ-ACR-01.')
param includeRegistry bool = true

@description('Azure OpenAI account (no model deployed, so no token cost). Off by default: some subscriptions are not allowed to create one.')
param includeAi bool = false

@description('Recovery Services vault with no protected items (no cost). Tests the backup checks.')
param includeBackupVault bool = true

@description('Random value for the two demo secrets. Generated at deploy time; never stored in the repo.')
@secure()
param demoSecretValue string = newGuid()

var tags = {
  lab: 'sc500'
  purpose: 'ai-readiness scan target (deliberately weak)'
  autoDelete: 'true'
}

resource rg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: 'rg-${namePrefix}-scantarget'
  location: location
  tags: tags
}

module weak 'weak.bicep' = {
  name: 'scantarget-weak'
  scope: rg
  params: {
    location: location
    tags: tags
    includeRegistry: includeRegistry
    includeAi: includeAi
    includeBackupVault: includeBackupVault
    demoSecretValue: demoSecretValue
  }
}

output resourceGroupName string = rg.name
