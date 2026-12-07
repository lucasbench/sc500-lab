// Lab network: one VNet, a workload subnet and a private-endpoint subnet,
// plus the private DNS zones that make private endpoints actually resolve.
// DNS is the usual reason a private endpoint "doesn't work" - see SC-500 Ch.6.

param location string
param namePrefix string
param tags object

var vnetName = 'vnet-${namePrefix}'

resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: ['10.20.0.0/16'] }
    subnets: [
      {
        name: 'snet-workload'
        properties: {
          addressPrefix: '10.20.1.0/24'
        }
      }
      {
        name: 'snet-privateendpoints'
        properties: {
          addressPrefix: '10.20.2.0/24'
          // Disabled = NSGs/UDRs are NOT applied to private endpoint traffic.
          // Set to 'Enabled' if you want to lab the NSG-on-PE behaviour (Ch.6.4).
          privateEndpointNetworkPolicies: 'Disabled'
        }
      }
    ]
  }
}

// --- Private DNS zones ---------------------------------------------------
var zoneNames = [
  'privatelink.vaultcore.azure.net'   // Key Vault
  'privatelink.blob.core.windows.net' // Storage blob
]

resource zones 'Microsoft.Network/privateDnsZones@2020-06-01' = [for z in zoneNames: {
  name: z
  location: 'global'
  tags: tags
}]

resource zoneLinks 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = [for (z, i) in zoneNames: {
  name: '${z}/link-${vnetName}'
  location: 'global'
  dependsOn: [ zones ]
  properties: {
    registrationEnabled: false
    virtualNetwork: { id: vnet.id }
  }
}]

output vnetId string = vnet.id
output workloadSubnetId string = '${vnet.id}/subnets/snet-workload'
output peSubnetId string = '${vnet.id}/subnets/snet-privateendpoints'
output kvZoneId string = resourceId('Microsoft.Network/privateDnsZones', 'privatelink.vaultcore.azure.net')
output blobZoneId string = resourceId('Microsoft.Network/privateDnsZones', 'privatelink.blob.core.windows.net')
