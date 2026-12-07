// SC-500 lab foundation - deploys at SUBSCRIPTION scope.
//   az deployment sub create -l eastus -f bicep/main.bicep -p bicep/main.bicepparam
targetScope = 'subscription'

@description('Short lowercase prefix used in resource names.')
@maxLength(8)
param namePrefix string = 'sc500'

param location string = 'eastus'

@description('Tag used by cost-check.sh / pause.sh / teardown.sh to find lab resources. Do not change without updating the scripts.')
param labTag string = 'sc500'

param enablePurgeProtection bool = false
param allowSharedKeyAccess bool = false

var tags = {
  lab: labTag
  purpose: 'SC-500 study lab'
  autoDelete: 'true'
}

resource rg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: 'rg-${namePrefix}-lab'
  location: location
  tags: tags
}

module law 'modules/loganalytics.bicep' = {
  name: 'law-deploy'
  scope: rg
  params: { location: location, namePrefix: namePrefix, tags: tags }
}

module net 'modules/network.bicep' = {
  name: 'net-deploy'
  scope: rg
  params: { location: location, namePrefix: namePrefix, tags: tags }
}

module kv 'modules/keyvault.bicep' = {
  name: 'kv-deploy'
  scope: rg
  params: {
    location: location
    namePrefix: namePrefix
    tags: tags
    peSubnetId: net.outputs.peSubnetId
    dnsZoneId: net.outputs.kvZoneId
    logAnalyticsId: law.outputs.workspaceId
    enablePurgeProtection: enablePurgeProtection
  }
}

module sa 'modules/storage.bicep' = {
  name: 'sa-deploy'
  scope: rg
  params: {
    location: location
    namePrefix: namePrefix
    tags: tags
    peSubnetId: net.outputs.peSubnetId
    dnsZoneId: net.outputs.blobZoneId
    allowSharedKeyAccess: allowSharedKeyAccess
  }
}

output resourceGroupName string = rg.name
output keyVaultName string = kv.outputs.keyVaultName
output storageAccountName string = sa.outputs.storageAccountName
output workspaceName string = law.outputs.workspaceName
