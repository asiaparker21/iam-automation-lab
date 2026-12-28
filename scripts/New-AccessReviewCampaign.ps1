#Requires -Version 7.4
<#
.SYNOPSIS
    Builds a user access review file: one row per person per managed group or privileged role.
#>
[CmdletBinding()]
param(
    [string]$RoleMapPath = (Join-Path $PSScriptRoot '..' 'config' 'role-map.json'),
    [string]$OutputDir   = (Join-Path $PSScriptRoot '..' 'output'),
    [string]$Campaign    = ('{0}-Q{1}' -f (Get-Date).Year, [math]::Ceiling((Get-Date).Month / 3))
)

$ErrorActionPreference = 'Stop'
$PSDefaultParameterValues = @{ '*-Mg*:ErrorAction' = 'Stop' }   # Graph cmdlets ignore the line above
if (-not (Get-MgContext)) { throw 'Not connected to Microsoft Graph.' }
Import-Module (Join-Path $PSScriptRoot '..' 'modules' 'IamLab') -Force

$roleMap      = Get-Content $RoleMapPath -Raw | ConvertFrom-Json
$rows         = [System.Collections.Generic.List[object]]::new()
$managerCache = @{}

function Get-Reviewer([string]$UserId) {
    if (-not $managerCache.ContainsKey($UserId)) {
        $m = try { Get-MgUserManager -UserId $UserId } catch { $null }
        $managerCache[$UserId] = if ($m) { $m.AdditionalProperties['userPrincipalName'] } else { 'IAM team (no manager)' }
    }
    $managerCache[$UserId]
}

function Add-Row($Type, $Access, $User, $Reviewer) {
    $rows.Add([pscustomobject]@{
        Campaign = $Campaign; AccessType = $Type; Access = $Access; User = $User; Reviewer = $Reviewer
        Decision = ''; Justification = ''; ReviewedOn = ''; RemediatedOn = ''
    })
}

foreach ($name in Get-IamLabManagedGroup -RoleMap $roleMap) {
    $g = Get-MgGroup -Filter "displayName eq '$name'" -Property 'id'
    foreach ($m in Get-MgGroupMember -GroupId $g.Id -All) {
        Add-Row 'Group' $name $m.AdditionalProperties['userPrincipalName'] (Get-Reviewer $m.Id)
    }
}
foreach ($role in Get-MgDirectoryRole -All) {
    foreach ($m in Get-MgDirectoryRoleMember -DirectoryRoleId $role.Id -All) {
        $who = $m.AdditionalProperties['userPrincipalName'] ?? $m.AdditionalProperties['displayName']
        Add-Row 'Directory role' $role.DisplayName $who 'Security lead (privileged access)'
    }
}

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
$path = Join-Path $OutputDir "access-review-$Campaign.csv"
$rows | Sort-Object Reviewer, User | Export-Csv $path
Write-Host "Review file: $path ($($rows.Count) rows, $(@($rows.Reviewer | Sort-Object -Unique).Count) reviewers)"
