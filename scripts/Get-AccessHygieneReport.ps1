#Requires -Version 7.4
<#
.SYNOPSIS
    Read-only access hygiene checks for Entra ID. Feeds user access reviews.
.EXAMPLE
    ./scripts/Get-AccessHygieneReport.ps1 -GuestReviewDays 0
#>
[CmdletBinding()]
param(
    [string]$ExceptionPath = (Join-Path $PSScriptRoot '..' 'grc' 'exception-register.csv'),
    [string]$OutputDir     = (Join-Path $PSScriptRoot '..' 'output'),
    [int]$MinGlobalAdmins  = 2,
    [int]$MaxGlobalAdmins  = 4,
    [int]$GuestReviewDays  = 90,
    [int]$InactiveDays     = 90,
    [switch]$IncludeSignInActivity
)

$ErrorActionPreference = 'Stop'
$PSDefaultParameterValues = @{ '*-Mg*:ErrorAction' = 'Stop' }   # Graph cmdlets ignore the line above
if (-not (Get-MgContext)) { throw 'Not connected to Microsoft Graph.' }

$now        = (Get-Date).ToUniversalTime()
$stamp      = $now.ToString('yyyyMMdd-HHmmss')
$findings   = [System.Collections.Generic.List[object]]::new()
$roleRows   = [System.Collections.Generic.List[object]]::new()
$exceptions = if (Test-Path $ExceptionPath) { @(Import-Csv $ExceptionPath) } else { @() }

function Add-Finding {
    param([string]$CheckId, [string]$Severity, [string]$Object, [string]$Detail, [string]$Control)
    $exc = $exceptions | Where-Object {
        $_.CheckId -eq $CheckId -and $Object -like $_.Object -and [datetime]$_.ExpiresOn -gt $now
    } | Select-Object -First 1
    $findings.Add([pscustomobject]@{
        CheckId     = $CheckId
        Severity    = $Severity
        Object      = $Object
        Detail      = $Detail
        Status      = if ($exc) { 'Excepted' } else { 'Open' }
        ExceptionId = if ($exc) { $exc.ExceptionId } else { '' }
        Control     = $Control
        CheckedUtc  = $now.ToString('yyyy-MM-ddTHH:mm:ssZ')
    })
}

# ---------- Load directory data once ----------
$users = @(Get-MgUser -All -Property 'id,displayName,userPrincipalName,userType,accountEnabled,employeeId,createdDateTime')
$byId  = @{}; foreach ($u in $users) { $byId[$u.Id] = $u }

$memberships = @{}   # object id -> group names
foreach ($g in Get-MgGroup -All -Property 'id,displayName') {
    foreach ($m in Get-MgGroupMember -GroupId $g.Id -All) {
        if (-not $memberships.ContainsKey($m.Id)) { $memberships[$m.Id] = [System.Collections.Generic.List[string]]::new() }
        $memberships[$m.Id].Add($g.DisplayName)
    }
}

# ---------- Privileged role inventory ----------
$privileged = @(
    'Global Administrator', 'Privileged Role Administrator', 'Privileged Authentication Administrator',
    'Security Administrator', 'User Administrator', 'Groups Administrator', 'Authentication Administrator',
    'Application Administrator', 'Cloud Application Administrator', 'Conditional Access Administrator',
    'Exchange Administrator', 'SharePoint Administrator', 'Helpdesk Administrator'
)
foreach ($role in Get-MgDirectoryRole -All) {
    if ($role.DisplayName -notin $privileged) { continue }
    foreach ($m in Get-MgDirectoryRoleMember -DirectoryRoleId $role.Id -All) {
        $type = $m.AdditionalProperties['@odata.type']
        $roleRows.Add([pscustomobject]@{
            Role          = $role.DisplayName
            PrincipalType = ($type -replace '#microsoft.graph.', '')
            Principal     = $m.AdditionalProperties['userPrincipalName'] ?? $m.AdditionalProperties['displayName']
            PrincipalId   = $m.Id
        })
    }
}

# AH-01: Global Administrator count
$gaCount = @($roleRows | Where-Object { $_.Role -eq 'Global Administrator' -and $_.PrincipalType -eq 'user' }).Count
if ($gaCount -lt $MinGlobalAdmins -or $gaCount -gt $MaxGlobalAdmins) {
    Add-Finding 'AH-01' 'High' 'Global Administrator' "Count is $gaCount; standard requires $MinGlobalAdmins to $MaxGlobalAdmins" 'AC-6(5); CC6.3'
}

# AH-02: privileged users with no MFA method
foreach ($userId in @($roleRows | Where-Object PrincipalType -eq 'user' | Select-Object -ExpandProperty PrincipalId -Unique)) {
    try { $methods = @(Get-MgUserAuthenticationMethod -UserId $userId) }
    catch {
        Add-Finding 'AH-02' 'High' $byId[$userId].UserPrincipalName "MFA status could not be read: $($_.Exception.Message)" 'IA-2(1); CC6.1; PCI DSS 8.4.1'
        continue
    }
    $mfa = @($methods | Where-Object { $_.AdditionalProperties['@odata.type'] -ne '#microsoft.graph.passwordAuthenticationMethod' })
    if ($mfa.Count -eq 0) {
        $roles = ($roleRows | Where-Object PrincipalId -eq $userId).Role -join ', '
        Add-Finding 'AH-02' 'High' $byId[$userId].UserPrincipalName "Holds $roles with no MFA method registered" 'IA-2(1); CC6.1; PCI DSS 8.4.1'
    }
}

# AH-03: disabled accounts that still hold group memberships
foreach ($u in $users | Where-Object { -not $_.AccountEnabled -and $memberships.ContainsKey($_.Id) }) {
    $held = $memberships[$u.Id]
    Add-Finding 'AH-03' 'Medium' $u.UserPrincipalName "Disabled but still in $($held.Count) group(s): $($held -join ', ')" 'AC-2(3); PS-4; CC6.2; PCI DSS 8.2.5'
}

# AH-04: enabled members not sourced from HR
foreach ($u in $users | Where-Object { $_.AccountEnabled -and $_.UserType -eq 'Member' -and -not $_.EmployeeId }) {
    Add-Finding 'AH-04' 'Medium' $u.UserPrincipalName 'Enabled member account with no employeeId (not sourced from HR)' 'AC-2; CC6.2'
}

# AH-05: employees with no manager
foreach ($u in $users | Where-Object { $_.AccountEnabled -and $_.EmployeeId }) {
    $mgr = try { Get-MgUserManager -UserId $u.Id } catch { $null }
    if (-not $mgr) { Add-Finding 'AH-05' 'Low' $u.UserPrincipalName 'Enabled employee has no manager to review their access' 'AC-2; AC-6(7)' }
}

# AH-06: old guest accounts
foreach ($u in $users | Where-Object { $_.UserType -eq 'Guest' -and $_.AccountEnabled -and $_.CreatedDateTime }) {
    $age = ($now - $u.CreatedDateTime.ToUniversalTime()).Days
    if ($age -ge $GuestReviewDays) {
        Add-Finding 'AH-06' 'Low' $u.UserPrincipalName "Guest account is $age days old; sponsor must confirm it is still needed" 'AC-2; CC6.2'
    }
}

# AH-07 (P1 stretch): inactive accounts
if ($IncludeSignInActivity) {
    try {
        foreach ($u in Get-MgUser -All -Property 'userPrincipalName,accountEnabled,signInActivity' | Where-Object AccountEnabled) {
            $last = $u.SignInActivity.LastSignInDateTime
            if (-not $last -or ($now - $last.ToUniversalTime()).Days -gt $InactiveDays) {
                Add-Finding 'AH-07' 'Medium' $u.UserPrincipalName "No interactive sign-in in $InactiveDays days" 'AC-2(3); PCI DSS 8.2.6'
            }
        }
    }
    catch { Write-Warning "AH-07 skipped: needs Entra ID P1 and AuditLog.Read.All. $($_.Exception.Message)" }
}

# AH-00: expired exceptions
foreach ($e in $exceptions | Where-Object { [datetime]$_.ExpiresOn -le $now }) {
    Add-Finding 'AH-00' 'Medium' $e.Object "Exception $($e.ExceptionId) for $($e.CheckId) expired $($e.ExpiresOn)" 'CA-7; risk acceptance review'
}

# ---------- Evidence ----------
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
$rank   = @{ High = 1; Medium = 2; Low = 3 }
$sorted = $findings | Sort-Object @{ e = { $_.Status -ne 'Open' } }, @{ e = { $rank[$_.Severity] } }, CheckId
$sorted   | Export-Csv (Join-Path $OutputDir "access-hygiene-$stamp.csv")
$roleRows | Export-Csv (Join-Path $OutputDir "privileged-roles-$stamp.csv")

$open = @($findings | Where-Object Status -eq 'Open').Count
$md = @(
    "## Access hygiene report, $($now.ToString('yyyy-MM-dd HH:mm')) UTC"
    ''
    "Open findings: **$open**. Excepted: **$($findings.Count - $open)**. Privileged assignments: **$($roleRows.Count)**."
    ''
    '| Check | Severity | Object | Detail | Status |'
    '| --- | --- | --- | --- | --- |'
) + ($sorted | ForEach-Object { "| $($_.CheckId) | $($_.Severity) | $($_.Object) | $($_.Detail) | $($_.Status) $($_.ExceptionId) |" })
$md | Set-Content (Join-Path $OutputDir "access-hygiene-$stamp.md")
if ($env:GITHUB_STEP_SUMMARY) { $md | Add-Content $env:GITHUB_STEP_SUMMARY }

$sorted | Format-Table CheckId, Severity, Object, Status, ExceptionId -AutoSize
