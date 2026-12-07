using 'main.bicep'

param namePrefix = 'sc500'
param location = 'eastus'

// Lab defaults: keep teardown clean.
// Flip enablePurgeProtection to true ONCE to observe the irreversible behaviour.
param enablePurgeProtection = false

// false = Entra-ID-only data plane. Set true temporarily if a tool needs keys.
param allowSharedKeyAccess = false
