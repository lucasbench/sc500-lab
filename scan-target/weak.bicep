// The deliberately weak resources. Each comment names the ai-readiness finding it should trigger.

param location string
param tags object
param includeRegistry bool
param includeAi bool
param includeBackupVault bool
@secure()
param demoSecretValue string

var suffix = uniqueString(resourceGroup().id)

// ---------- Storage: AZ-ST-01, -02, -03, -05 ----------
resource stWeak 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: take('stweak${suffix}', 24)
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    allowSharedKeyAccess: true          // AZ-ST-01
    allowBlobPublicAccess: true         // AZ-ST-02 (no container is actually made public)
    publicNetworkAccess: 'Enabled'      // AZ-ST-03, with defaultAction Allow
    networkAcls: { defaultAction: 'Allow', bypass: 'AzureServices' }
    supportsHttpsTrafficOnly: false     // AZ-ST-05
    minimumTlsVersion: 'TLS1_2'         // Azure no longer accepts 1.0/1.1 here, so AZ-ST-04 isn't tested
  }
}

// Negative control: no finding may name it.
resource stGood 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: take('stgood${suffix}', 24)
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    allowSharedKeyAccess: false
    allowBlobPublicAccess: false
    publicNetworkAccess: 'Disabled'
    networkAcls: { defaultAction: 'Deny', bypass: 'AzureServices' }
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
  }
}

// ---------- Key Vault: AZ-KV-02, -03, -04, -05, -06 ----------
resource kvWeak 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: take('kvweak${suffix}', 24)
  location: location
  tags: tags
  properties: {
    tenantId: subscription().tenantId
    sku: { family: 'A', name: 'standard' }
    enableRbacAuthorization: false      // AZ-KV-03: legacy access policies
    accessPolicies: []
    enableSoftDelete: true
    softDeleteRetentionInDays: 7        // shortest, so teardown frees the name sooner
    // purge protection left off: AZ-KV-02 (and teardown can purge it)
    publicNetworkAccess: 'Enabled'      // AZ-KV-04
    networkAcls: { defaultAction: 'Allow', bypass: 'AzureServices' }
  }
}

resource secretExpired 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: kvWeak
  name: 'expired-demo-secret'           // AZ-KV-05: enabled, expired 2025-01-01
  properties: {
    value: demoSecretValue
    attributes: { enabled: true, exp: 1735689600 }
  }
}

resource secretNoExpiry 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: kvWeak
  name: 'no-expiry-demo-secret'         // AZ-KV-06
  properties: { value: demoSecretValue }
}

// ---------- Network: AZ-NW-01, -02, -03 ----------
resource nsgWeak 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-weak'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'allow-rdp-internet'      // AZ-NW-01 (no VM behind it, so nothing is exposed)
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: 'Internet'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '3389'
        }
      }
      {
        name: 'allow-sql-any'           // AZ-NW-02
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '1433'
        }
      }
    ]
  }
}

// Negative control: RDP only from one documentation-range address.
resource nsgGood 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-good'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'rdp-office-only'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: '203.0.113.10/32'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '3389'
        }
      }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-scantarget'
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: [ '10.30.0.0/16' ] }
    subnets: [
      {
        name: 'snet-weak'
        properties: { addressPrefix: '10.30.1.0/24', networkSecurityGroup: { id: nsgWeak.id } }
      }
      {
        name: 'snet-good'
        properties: { addressPrefix: '10.30.2.0/24', networkSecurityGroup: { id: nsgGood.id } }
      }
      {
        name: 'snet-bare'               // AZ-NW-03: no NSG
        properties: { addressPrefix: '10.30.3.0/24' }
      }
    ]
  }
}

// ---------- Logging: AZ-LOG-02 ----------
resource law 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'law-scantarget'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30                 // AZ-LOG-02: under 90 days
  }
}

// ---------- App Service (Free F1 plan): AZ-APP-01, -02, -03, -05, -06 ----------
resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: 'asp-scantarget'
  location: location
  tags: tags
  sku: { name: 'F1', tier: 'Free' }
  properties: {}
}

resource app 'Microsoft.Web/sites@2023-12-01' = {
  name: 'app-weak-${suffix}'
  location: location
  tags: tags
  properties: {
    serverFarmId: plan.id
    httpsOnly: false                    // AZ-APP-01
    siteConfig: {
      minTlsVersion: '1.0'              // AZ-APP-02 (Azure may refuse this; then it's 'may')
      ftpsState: 'AllAllowed'           // AZ-APP-03
    }
  }
  // no managed identity: AZ-APP-06
}

resource scmBasicAuth 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2023-12-01' = {
  parent: app
  name: 'scm'
  properties: { allow: true }           // AZ-APP-05
}

// ---------- Optional: AZ-ACR-01 ----------
resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = if (includeRegistry) {
  name: take('acrweak${suffix}', 50)
  location: location
  tags: tags
  sku: { name: 'Basic' }
  properties: { adminUserEnabled: true }
}

// ---------- Optional: AZ-AI-01, -02 ----------
resource oai 'Microsoft.CognitiveServices/accounts@2024-10-01' = if (includeAi) {
  name: 'oai-weak-${suffix}'
  location: location
  tags: tags
  kind: 'OpenAI'
  sku: { name: 'S0' }
  properties: {
    customSubDomainName: 'oai-weak-${suffix}'
    disableLocalAuth: false             // AZ-AI-01
    publicNetworkAccess: 'Enabled'      // AZ-AI-02
  }
}

// ---------- Optional: AZ-BK-01, -02, -03 ----------
resource rsv 'Microsoft.RecoveryServices/vaults@2024-04-01' = if (includeBackupVault) {
  name: 'rsv-weak'
  location: location
  tags: tags
  sku: { name: 'RS0', tier: 'Standard' }
  properties: {
    publicNetworkAccess: 'Enabled'
    securitySettings: {
      softDeleteSettings: { softDeleteState: 'Disabled' }   // AZ-BK-01
      immutabilitySettings: { state: 'Disabled' }            // AZ-BK-02
    }
  }
}
