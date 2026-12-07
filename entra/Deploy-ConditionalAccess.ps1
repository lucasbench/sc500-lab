<#
  Lab 2: Conditional Access as code (Microsoft Graph PowerShell).
  Creates a REPORT-ONLY policy requiring phishing-resistant MFA for a test group.

  Report-only is the whole point: Entra evaluates and logs what WOULD have
  happened without affecting anyone. Review the Insights workbook before enabling.

  Prereq:  Install-Module Microsoft.Graph -Scope CurrentUser
  Licence: Entra ID P1 (P2 for the risk-based variants)
#>
param(
  [string]$GroupDisplayName = 'sg-sc500-ca-test',
  [string]$PolicyName       = 'SC500 - Require phishing-resistant MFA (report-only)',
  [switch]$Enable   # omit to stay report-only; this script never enables by default
)

Connect-MgGraph -Scopes 'Policy.ReadWrite.ConditionalAccess','Policy.Read.All',
                        'Group.ReadWrite.All','Application.Read.All'

# --- test group ---
$group = Get-MgGroup -Filter "displayName eq '$GroupDisplayName'" -ErrorAction SilentlyContinue
if (-not $group) {
  $group = New-MgGroup -DisplayName $GroupDisplayName -MailEnabled:$false `
            -MailNickname 'sgsc500catest' -SecurityEnabled:$true
  Write-Host "Created group $GroupDisplayName"
}

# --- built-in authentication strength: Phishing-resistant MFA ---
$strength = Get-MgPolicyAuthenticationStrengthPolicy |
            Where-Object { $_.DisplayName -eq 'Phishing-resistant MFA' }
if (-not $strength) { throw 'Phishing-resistant MFA strength not found in this tenant.' }

# --- break-glass exclusion ---
# ALWAYS exclude at least one emergency account. A Block or a broken grant
# control with no exclusion is how tenants get locked out.
$breakGlass = Get-MgUser -Filter "startswith(userPrincipalName,'breakglass')" -ErrorAction SilentlyContinue
$excludeIds = @()
if ($breakGlass) { $excludeIds = @($breakGlass.Id) }
else { Write-Warning 'No breakglass* account found. Create one before enabling ANY policy.' }

$params = @{
  DisplayName = $PolicyName
  # enabledForReportingButNotEnforced = report-only
  State = $(if ($Enable) { 'enabled' } else { 'enabledForReportingButNotEnforced' })
  Conditions = @{
    Users = @{
      IncludeGroups = @($group.Id)
      ExcludeUsers  = $excludeIds
    }
    Applications = @{ IncludeApplications = @('All') }
    ClientAppTypes = @('all')
  }
  GrantControls = @{
    Operator = 'AND'
    BuiltInControls = @()
    AuthenticationStrength = @{ Id = $strength.Id }
  }
}

$existing = Get-MgIdentityConditionalAccessPolicy -Filter "displayName eq '$PolicyName'" -ErrorAction SilentlyContinue
if ($existing) {
  Update-MgIdentityConditionalAccessPolicy -ConditionalAccessPolicyId $existing.Id -BodyParameter $params
  Write-Host "Updated policy: $PolicyName"
} else {
  $new = New-MgIdentityConditionalAccessPolicy -BodyParameter $params
  Write-Host "Created policy: $PolicyName (id $($new.Id))"
}

Write-Host ''
Write-Host 'State:' $params.State
Write-Host 'Next: Entra admin center > Protection > Conditional Access > Insights and reporting'
Write-Host 'Review impact for several days before re-running with -Enable.'
