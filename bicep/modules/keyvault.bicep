// Lab 7: hardened Key Vault with a private endpoint.
// Mirrors SC-500 Ch.2: RBAC data plane, no public access, soft delete.

param location string
param namePrefix string
param tags object
param peSubnetId string
param dnsZoneId string
param logAnalyticsId string

@description('Purge protection is IRREVERSIBLE. True is the exam-correct hardened setting and is REQUIRED for customer-managed keys, but it means this vault cannot be fully purged for the retention period - the name stays reserved and teardown leaves a soft-deleted shell. Keep false for a disposable lab; flip to true once to see the behaviour, using a name you are happy to lose.')
param enablePurgeProtection bool = false

var kvName = 'kv-${namePrefix}-${uniqueString(resourceGroup().id)}'

resource kv 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: take(kvName, 24)
  location: location
  tags: tags
  properties: {
    tenantId: subscription().tenantId
    sku: { family: 'A', name: 'standard' }

    // Data plane via Azure RBAC, not access policies.
    // Only RBAC supports per-secret scoping and PIM elevation.
    enableRbacAuthorization: true

    enableSoftDelete: true          // always on; cannot be disabled
    softDeleteRetentionInDays: 90
    enablePurgeProtection: enablePurgeProtection ? true : null  // 'false' is rejected by the API; omit instead

    publicNetworkAccess: 'Disabled'
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'       // needed by some platform integrations
      ipRules: []
      virtualNetworkRules: []
    }
  }
}

// Send AuditEvent (who read which secret) to Log Analytics.
// This is the resource the custom policy in /policy enforces.
resource kvDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'to-law'
  scope: kv
  properties: {
    workspaceId: logAnalyticsId
    logs: [ { categoryGroup: 'allLogs', enabled: true } ]
    metrics: [ { category: 'AllMetrics', enabled: true } ]
  }
}

resource pe 'Microsoft.Network/privateEndpoints@2023-11-01' = {
  name: 'pe-${kv.name}'
  location: location
  tags: tags
  properties: {
    subnet: { id: peSubnetId }
    privateLinkServiceConnections: [
      {
        name: 'kv-connection'
        properties: {
          privateLinkServiceId: kv.id
          groupIds: [ 'vault' ]     // one PE per sub-resource
        }
      }
    ]
  }
}

// Without this, the public hostname never resolves to the private IP.
resource peDns 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-11-01' = {
  parent: pe
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      { name: 'vaultcore', properties: { privateDnsZoneId: dnsZoneId } }
    ]
  }
}

output keyVaultName string = kv.name
output keyVaultId string = kv.id
