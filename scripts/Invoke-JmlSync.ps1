#Requires -Version 7.4
<#
.SYNOPSIS
    Reconciles Entra ID accounts and birthright groups with the HR feed.
.DESCRIPTION
    Pass 1 creates, re-enables, updates or disables accounts.
    Pass 2 sets managers and reconciles every group named in role-map.json.
    Every change, or planned change under -WhatIf, is written to output/jml-audit-<UTC>.csv.
.EXAMPLE
    Connect-IamLab
    ./scripts/Invoke-JmlSync.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$HrFeedPath  = (Join-Path $PSScriptRoot '..' 'data' 'hr-feed.csv'),
    [string]$RoleMapPath = (Join-Path $PSScriptRoot '..' 'config' 'role-map.json'),
    [string]$OutputDir   = (Join-Path $PSScriptRoot '..' 'output'),
    [string]$Domain
)

$ErrorActionPreference = 'Stop'
$PSDefaultParameterValues = @{ '*-Mg*:ErrorAction' = 'Stop' }   # Graph cmdlets ignore the line above
Import-Module (Join-Path $PSScriptRoot '..' 'modules' 'IamLab') -Force
$ctx = Get-MgContext
if (-not $ctx) { throw 'Not connected to Microsoft Graph. Run Connect-IamLab first.' }
if (-not $Domain) { $Domain = (Get-IamLabSettings).Domain }

$script:cmdlet = $PSCmdlet
$script:runId  = [guid]::NewGuid().ToString()
$script:audit  = [System.Collections.Generic.List[object]]::new()
$performedBy   = $ctx.AppName
$stamp         = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss')

function Invoke-Change {
    param([string]$Action, [string]$EmployeeId, [string]$Upn, [string]$Detail, [scriptblock]$Do)
    $result = 'Success'
    if ($Do) {
        $result = 'WhatIf'
        if ($script:cmdlet.ShouldProcess("$Upn ($EmployeeId)", "${Action}: $Detail")) {
            try   { & $Do | Out-Null; $result = 'Success' }
            catch { $result = "Failed: $($_.Exception.Message)" }
        }
    }
    $script:audit.Add([pscustomobject]@{
        TimestampUtc      = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
        RunId             = $script:runId
        Action            = $Action
        EmployeeId        = $EmployeeId
        UserPrincipalName = $Upn
        Detail            = $Detail
        Result            = $result
        PerformedBy       = $performedBy
    })
}

# ---------- Inputs ----------
$hr      = @(Import-Csv -Path $HrFeedPath)
$roleMap = Get-Content -Path $RoleMapPath -Raw | ConvertFrom-Json
$managed = @(Get-IamLabManagedGroup -RoleMap $roleMap)

$dupes = @($hr | Group-Object EmployeeId | Where-Object Count -gt 1)
if ($dupes) { throw "Duplicate EmployeeId in HR feed: $($dupes.Name -join ', ')" }

$groups = @{}
foreach ($name in $managed) {
    $g = @(Get-MgGroup -Filter "displayName eq '$name'" -Property 'id,displayName')
    if ($g.Count -ne 1) { throw "Expected exactly one group named '$name', found $($g.Count)." }
    $memberIds = @(Get-MgGroupMember -GroupId $g[0].Id -All | Select-Object -ExpandProperty Id)
    $groups[$name] = [pscustomobject]@{
        Id      = $g[0].Id
        Members = [System.Collections.Generic.HashSet[string]]::new([string[]]$memberIds)
    }
}

$byEmpId = @{}
$upns    = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
Get-MgUser -All -Property 'id,displayName,userPrincipalName,employeeId,department,jobTitle,accountEnabled' |
    ForEach-Object {
        [void]$upns.Add($_.UserPrincipalName)
        if ($_.EmployeeId) { $byEmpId[$_.EmployeeId] = $_ }
    }

# ---------- Pass 1: accounts ----------
foreach ($r in $hr) {
    $empId  = $r.EmployeeId.Trim()
    $dept   = $r.Department.Trim()
    $title  = $r.JobTitle.Trim()
    $u      = $byEmpId[$empId]
    $action = Get-IamLabJmlAction -HrRecord $r -EntraUser $u

    switch ($action) {
        'Joiner' {
            $upn = Get-IamLabUpn -FirstName $r.FirstName -LastName $r.LastName -Domain $Domain -ExistingUpns $upns
            [void]$upns.Add($upn)
            Invoke-Change 'Joiner' $empId $upn "Create account: $dept, $title" {
                $body = @{
                    AccountEnabled    = $true
                    DisplayName       = "$($r.FirstName.Trim()) $($r.LastName.Trim())"
                    GivenName         = $r.FirstName.Trim()
                    Surname           = $r.LastName.Trim()
                    UserPrincipalName = $upn
                    MailNickname      = $upn.Split('@')[0]
                    EmployeeId        = $empId
                    Department        = $dept
                    JobTitle          = $title
                    UsageLocation     = 'US'
                    PasswordProfile   = @{
                        Password                      = New-IamLabTempPassword
                        ForceChangePasswordNextSignIn = $true
                    }
                }
                $byEmpId[$empId] = New-MgUser -BodyParameter $body
            }
        }
        'Rehire' {
            Invoke-Change 'Rehire' $empId $u.UserPrincipalName "Re-enable account: $dept, $title" {
                Update-MgUser -UserId $u.Id -AccountEnabled -Department $dept -JobTitle $title
            }
        }
        'Mover' {
            $detail = "Department '$($u.Department)' -> '$dept'; JobTitle '$($u.JobTitle)' -> '$title'"
            Invoke-Change 'Mover' $empId $u.UserPrincipalName $detail {
                Update-MgUser -UserId $u.Id -Department $dept -JobTitle $title
            }
        }
        'Leaver' {
            Invoke-Change 'Leaver' $empId $u.UserPrincipalName 'Disable account and revoke all sessions' {
                Update-MgUser -UserId $u.Id -AccountEnabled:$false
                Revoke-MgUserSignInSession -UserId $u.Id
            }
        }
    }
}

# ---------- Pass 2: managers and birthright groups ----------
foreach ($r in $hr) {
    $empId = $r.EmployeeId.Trim()
    $u     = $byEmpId[$empId]
    if (-not $u) { continue }   # a joiner under -WhatIf has no account yet

    $active = $r.Status.Trim() -eq 'Active'
    $wanted = if ($active) { @(Get-IamLabEntitlement -HrRecord $r -RoleMap $roleMap) } else { @() }

    foreach ($name in $managed) {
        $g   = $groups[$name]
        $has = $g.Members.Contains($u.Id)
        if ($wanted -contains $name -and -not $has) {
            Invoke-Change 'GrantAccess' $empId $u.UserPrincipalName "Add to $name" {
                New-MgGroupMember -GroupId $g.Id -DirectoryObjectId $u.Id
            }
        }
        elseif ($wanted -notcontains $name -and $has) {
            Invoke-Change 'RemoveAccess' $empId $u.UserPrincipalName "Remove from $name" {
                Remove-MgGroupMemberByRef -GroupId $g.Id -DirectoryObjectId $u.Id
            }
        }
    }

    $mgrEmpId = "$($r.ManagerEmployeeId)".Trim()
    if ($active -and $mgrEmpId) {
        $mgr = $byEmpId[$mgrEmpId]
        if (-not $mgr) { Write-Warning "Manager $mgrEmpId of employee $empId has no account yet."; continue }
        $currentMgrId = try { (Get-MgUserManager -UserId $u.Id).Id } catch { $null }
        if ($currentMgrId -ne $mgr.Id) {
            Invoke-Change 'SetManager' $empId $u.UserPrincipalName "Manager -> $($mgr.UserPrincipalName)" {
                Set-MgUserManagerByRef -UserId $u.Id -BodyParameter @{
                    '@odata.id' = "https://graph.microsoft.com/v1.0/users/$($mgr.Id)"
                }
            }
        }
    }
}

# ---------- Evidence ----------
if ($script:audit.Count -eq 0) { Invoke-Change 'NoChange' '' '' 'HR feed and Entra ID already match' $null }

New-Item -ItemType Directory -Path $OutputDir -Force -WhatIf:$false | Out-Null
$auditPath = Join-Path $OutputDir "jml-audit-$stamp.csv"
$script:audit | Export-Csv -Path $auditPath -WhatIf:$false
$script:audit | Group-Object Action, Result -NoElement | Sort-Object Name | Format-Table -AutoSize
Write-Host "Evidence: $auditPath (run $($script:runId))"
if ($script:audit.Result -like 'Failed*') { throw 'One or more changes failed. See the audit file.' }