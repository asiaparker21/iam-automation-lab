#Requires -Version 7.4
<#
.SYNOPSIS
    Inventories app registration credentials and Graph application permissions, and flags rotation risks.
.EXAMPLE
    ./scripts/Get-AppCredentialExpiry.ps1 -FailOnHigh
#>
[CmdletBinding()]
param(
    [string]$ExceptionPath = (Join-Path $PSScriptRoot '..' 'grc' 'exception-register.csv'),
    [string]$OutputDir     = (Join-Path $PSScriptRoot '..' 'output'),
    [int]$WarnDays         = 30,
    [int]$CriticalDays     = 14,
    [int]$MaxLifetimeDays  = 180,
    [switch]$FailOnHigh
)

$ErrorActionPreference = 'Stop'
$PSDefaultParameterValues = @{ '*-Mg*:ErrorAction' = 'Stop' }   # Graph cmdlets ignore the line above
if (-not (Get-MgContext)) { throw 'Not connected to Microsoft Graph.' }

$now        = (Get-Date).ToUniversalTime()
$stamp      = $now.ToString('yyyyMMdd-HHmmss')
$findings   = [System.Collections.Generic.List[object]]::new()
$credRows   = [System.Collections.Generic.List[object]]::new()
$permRows   = [System.Collections.Generic.List[object]]::new()
$exceptions = if (Test-Path $ExceptionPath) { @(Import-Csv $ExceptionPath) } else { @() }

function Add-Finding {
    param([string]$CheckId, [string]$Severity, [string]$Object, [string]$Detail, [string]$Control)
    $exc = $exceptions | Where-Object {
        $_.CheckId -eq $CheckId -and $Object -like $_.Object -and [datetime]$_.ExpiresOn -gt $now
    } | Select-Object -First 1
    $findings.Add([pscustomobject]@{
        CheckId = $CheckId; Severity = $Severity; Object = $Object; Detail = $Detail
        Status = if ($exc) { 'Excepted' } else { 'Open' }
        ExceptionId = if ($exc) { $exc.ExceptionId } else { '' }
        Control = $Control; CheckedUtc = $now.ToString('yyyy-MM-ddTHH:mm:ssZ')
    })
}

# Map Graph app role IDs to permission names such as User.ReadWrite.All
$graphSp    = Get-MgServicePrincipal -Filter "appId eq '00000003-0000-0000-c000-000000000000'" -Property 'id,appRoles'
$graphRoles = @{}; foreach ($r in $graphSp.AppRoles) { $graphRoles["$($r.Id)"] = $r.Value }
$highImpact = 'ReadWrite\.All$|^Directory\.|^RoleManagement\.ReadWrite|^AppRoleAssignment\.ReadWrite|^Application\.ReadWrite'

foreach ($app in Get-MgApplication -All -Property 'id,appId,displayName,passwordCredentials,keyCredentials') {
    $creds = @(
        $app.PasswordCredentials | ForEach-Object { [pscustomobject]@{ Type = 'Secret';      Name = $_.DisplayName; Start = $_.StartDateTime; End = $_.EndDateTime } }
        $app.KeyCredentials      | ForEach-Object { [pscustomobject]@{ Type = 'Certificate'; Name = $_.DisplayName; Start = $_.StartDateTime; End = $_.EndDateTime } }
    )
    foreach ($c in $creds) {
        $daysLeft = [int][math]::Floor(($c.End.ToUniversalTime() - $now).TotalDays)
        $lifetime = [int]($c.End - $c.Start).TotalDays
        $state    = if ($daysLeft -lt 0) { 'Expired' } elseif ($daysLeft -le $CriticalDays) { 'Critical' } elseif ($daysLeft -le $WarnDays) { 'Warning' } else { 'OK' }
        $label    = "$($c.Type) '$($c.Name)'"
        $credRows.Add([pscustomobject]@{
            App = $app.DisplayName; Type = $c.Type; Name = $c.Name
            ExpiresUtc = $c.End.ToUniversalTime().ToString('yyyy-MM-dd'); DaysLeft = $daysLeft; LifetimeDays = $lifetime; State = $state
        })
        switch ($state) {
            'Expired'  { Add-Finding 'CR-01' 'Medium' $app.DisplayName "$label expired $(-$daysLeft) days ago; remove it" 'IA-5; CM-8' }
            'Critical' { Add-Finding 'CR-02' 'High'   $app.DisplayName "$label expires in $daysLeft days; rotate now" 'IA-5; PCI DSS 8.6.3' }
            'Warning'  { Add-Finding 'CR-02' 'Medium' $app.DisplayName "$label expires in $daysLeft days; schedule rotation" 'IA-5; PCI DSS 8.6.3' }
        }
        if ($lifetime -gt $MaxLifetimeDays) {
            Add-Finding 'CR-05' 'Low' $app.DisplayName "$label lifetime is $lifetime days; standard maximum is $MaxLifetimeDays" 'IA-5'
        }
    }

    foreach ($f in Get-MgApplicationFederatedIdentityCredential -ApplicationId $app.Id -All) {
        $credRows.Add([pscustomobject]@{
            App = $app.DisplayName; Type = 'Federated'; Name = $f.Name
            ExpiresUtc = 'never (no secret)'; DaysLeft = $null; LifetimeDays = $null; State = 'OK'
        })
    }

    $secretCount = @($app.PasswordCredentials).Count
    if ($secretCount -gt 0) {
        Add-Finding 'CR-03' 'Medium' $app.DisplayName "Uses $secretCount client secret(s); prefer a certificate or federated credential" 'IA-5(2)'
    }
    if (@(Get-MgApplicationOwner -ApplicationId $app.Id -All).Count -eq 0) {
        Add-Finding 'CR-04' 'Medium' $app.DisplayName 'No owner; no one is accountable for rotation or review' 'CM-8; AC-2'
    }

    $sp = Get-MgServicePrincipal -Filter "appId eq '$($app.AppId)'" -Property 'id'
    if ($sp) {
        foreach ($a in Get-MgServicePrincipalAppRoleAssignment -ServicePrincipalId $sp.Id -All | Where-Object ResourceId -eq $graphSp.Id) {
            $perm = $graphRoles["$($a.AppRoleId)"]
            $risk = if ($perm -match $highImpact) { 'High impact' } else { 'Standard' }
            $permRows.Add([pscustomobject]@{ App = $app.DisplayName; Permission = $perm; Risk = $risk })
            if ($risk -eq 'High impact') {
                Add-Finding 'CR-06' 'Medium' $app.DisplayName "Holds $perm; confirm it is still required" 'AC-6; AC-6(7); PCI DSS 7.2.5'
            }
        }
    }
}

# ---------- Evidence ----------
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
$rank   = @{ High = 1; Medium = 2; Low = 3 }
$sorted = $findings | Sort-Object @{ e = { $_.Status -ne 'Open' } }, @{ e = { $rank[$_.Severity] } }, CheckId
$sorted   | Export-Csv (Join-Path $OutputDir "app-credential-findings-$stamp.csv")
$credRows | Sort-Object DaysLeft | Export-Csv (Join-Path $OutputDir "app-credentials-$stamp.csv")
$permRows | Export-Csv (Join-Path $OutputDir "app-permissions-$stamp.csv")

$open = @($findings | Where-Object Status -eq 'Open').Count
$md = @(
    "## App credential report, $($now.ToString('yyyy-MM-dd HH:mm')) UTC"
    ''
    "Credentials tracked: **$($credRows.Count)**. Open findings: **$open**. Excepted: **$($findings.Count - $open)**."
    ''
    '| Check | Severity | App | Detail | Status |'
    '| --- | --- | --- | --- | --- |'
) + ($sorted | ForEach-Object { "| $($_.CheckId) | $($_.Severity) | $($_.Object) | $($_.Detail) | $($_.Status) $($_.ExceptionId) |" })
$md | Set-Content (Join-Path $OutputDir "app-credentials-$stamp.md")
if ($env:GITHUB_STEP_SUMMARY) { $md | Add-Content $env:GITHUB_STEP_SUMMARY }

$credRows | Sort-Object DaysLeft | Format-Table App, Type, Name, ExpiresUtc, DaysLeft, State -AutoSize
if ($FailOnHigh -and ($findings | Where-Object { $_.Status -eq 'Open' -and $_.Severity -eq 'High' })) {
    throw 'Open High findings: see the report.'
}
