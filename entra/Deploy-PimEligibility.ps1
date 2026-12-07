<#
  Lab 3: PIM eligible assignment as code.

  Creates an ELIGIBLE (not active) assignment for a directory role, so the user
  must activate it. Pair with role settings requiring approval + justification.

  Prereq:  Install-Module Microsoft.Graph -Scope CurrentUser
  Licence: Entra ID P2
#>
param(
  [Parameter(Mandatory)] [string]$UserPrincipalName,
  [string]$RoleName = 'Security Reader',   # pick something harmless for a lab
  [int]$EligibleForDays = 30
)

Connect-MgGraph -Scopes 'RoleManagement.ReadWrite.Directory','User.Read.All'

$user = Get-MgUser -UserId $UserPrincipalName
$role = Get-MgRoleManagementDirectoryRoleDefinition -Filter "displayName eq '$RoleName'"
if (-not $role) { throw "Role '$RoleName' not found." }

$body = @{
  Action           = 'adminAssign'
  Justification    = 'SC-500 lab: eligible assignment'
  RoleDefinitionId = $role.Id
  DirectoryScopeId = '/'
  PrincipalId      = $user.Id
  ScheduleInfo     = @{
    StartDateTime = (Get-Date).ToUniversalTime()
    Expiration    = @{ Type = 'afterDuration'; Duration = "P$($EligibleForDays)D" }
  }
}

$req = New-MgRoleManagementDirectoryRoleEligibilityScheduleRequest -BodyParameter $body
Write-Host "Eligible assignment created. Request id: $($req.Id)"

Write-Host ''
Write-Host 'Inspect the activation settings (approval, justification, max duration):'
Write-Host "  Get-MgPolicyRoleManagementPolicyAssignment -Filter \"scopeId eq '/' and scopeType eq 'DirectoryRole' and roleDefinitionId eq '$($role.Id)'\""
Write-Host ''
Write-Host 'Note: editing those settings via Graph means patching unifiedRoleManagementPolicyRule'
Write-Host 'objects individually - fiddly. Doing it once in the portal is faster, and the'
Write-Host 'exam asks about the SETTINGS (Require approval to activate, Activation maximum'
Write-Host 'duration), not the API. Then activate as the user and read the audit entry.'
