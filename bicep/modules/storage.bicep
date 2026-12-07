// Lab 8: hardened storage account with a blob private endpoint.
// Mirrors SC-500 Ch.4. Every property here closes a specific default.

param location string
param namePrefix string
param tags object
param peSubnetId string
param dnsZoneId string

@description('Disabling shared key access forces all data-plane auth through Entra ID. It can break tools and some deployment tasks that expect account keys - that breakage is the point of the lab.')
param allowSharedKeyAccess bool = false

var saName = toLower(take('st${namePrefix}${uniqueString(resourceGroup().id)}', 24))

resource sa 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: saName
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    allowSharedKeyAccess: allowSharedKeyAccess  // false => Entra ID only
    allowBlobPublicAccess: false                // overrides any container setting
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    publicNetworkAccess: 'Disabled'
    defaultToOAuthAuthentication: true
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
      ipRules: []
      virtualNetworkRules: []
    }
    encryption: {
      requireInfrastructureEncryption: false  // can ONLY be set at creation
      services: {
        blob: { enabled: true, keyType: 'Account' }
        file: { enabled: true, keyType: 'Account' }
      }
      keySource: 'Microsoft.Storage'
    }
  }
}

resource blobSvc 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: sa
  name: 'default'
  properties: {
    deleteRetentionPolicy: { enabled: true, days: 7 }        // soft delete for blobs
    containerDeleteRetentionPolicy: { enabled: true, days: 7 }
    isVersioningEnabled: true
  }
}

resource pe 'Microsoft.Network/privateEndpoints@2023-11-01' = {
  name: 'pe-${sa.name}-blob'
  location: location
  tags: tags
  properties: {
    subnet: { id: peSubnetId }
    privateLinkServiceConnections: [
      {
        name: 'blob-connection'
        properties: {
          privateLinkServiceId: sa.id
          groupIds: [ 'blob' ]   // 'file', 'queue', 'table', 'dfs' each need their own PE
        }
      }
    ]
  }
}

resource peDns 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-11-01' = {
  parent: pe
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      { name: 'blob', properties: { privateDnsZoneId: dnsZoneId } }
    ]
  }
}

output storageAccountName string = sa.name
output storageAccountId string = sa.id
