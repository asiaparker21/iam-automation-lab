#Requires -Version 7.4
Set-StrictMode -Version Latest

function Get-IamLabSettings {
    [CmdletBinding()]
    param(
        [string]$Path = (Join-Path $PSScriptRoot '..' '..' 'config' 'lab-settings.json')
    )
    if (-not (Test-Path -Path $Path)) {
        throw "Settings not found at $Path. Copy lab-settings.example.json to lab-settings.json and fill it in."
    }
    Get-Content -Path $Path -Raw | ConvertFrom-Json
}

function Connect-IamLab {
    [CmdletBinding()]
    param([string]$SettingsPath)

    $s = if ($SettingsPath) { Get-IamLabSettings -Path $SettingsPath } else { Get-IamLabSettings }
    $params = @{ TenantId = $s.TenantId; ClientId = $s.JmlClientId; NoWelcome = $true }

    if ($s.CertificateThumbprint) {
        $params.CertificateThumbprint = $s.CertificateThumbprint
    }
    else {
        $pfxPassword = Read-Host -AsSecureString -Prompt "Password for $($s.CertificatePath)"
        $params.Certificate = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new(
            $s.CertificatePath, $pfxPassword)
    }
    Connect-MgGraph @params
    $ctx = Get-MgContext
    Write-Host "Connected as '$($ctx.AppName)' ($($ctx.AuthType)). Permissions: $($ctx.Scopes -join ', ')"
}

function Get-IamLabUpn {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][string]$FirstName,
        [Parameter(Mandatory)][string]$LastName,
        [Parameter(Mandatory)][string]$Domain,
        [System.Collections.Generic.HashSet[string]]$ExistingUpns =
            [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    )
    $clean = {
        param([string]$Text)
        $decomposed = $Text.Trim().ToLowerInvariant().Normalize([Text.NormalizationForm]::FormD)
        $noAccents  = ($decomposed.ToCharArray() | Where-Object {
            [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark'
        }) -join ''
        $noAccents -replace '[^a-z]', ''
    }
    $base = '{0}.{1}' -f (& $clean $FirstName), (& $clean $LastName)
    $upn  = "$base@$Domain"
    $n    = 2
    while ($ExistingUpns.Contains($upn)) { $upn = "$base$n@$Domain"; $n++ }
    $upn
}

function Get-IamLabJmlAction {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)]$HrRecord, $EntraUser)

    $status = "$($HrRecord.Status)".Trim()
    if ($status -eq 'Terminated') {
        if ($EntraUser -and $EntraUser.AccountEnabled) { return 'Leaver' }
        return 'NoChange'
    }
    if ($status -ne 'Active') {
        throw "Unknown Status '$status' for EmployeeId $($HrRecord.EmployeeId). Expected Active or Terminated."
    }
    if (-not $EntraUser)                { return 'Joiner' }
    if (-not $EntraUser.AccountEnabled) { return 'Rehire' }
    if ("$($EntraUser.Department)" -ne "$($HrRecord.Department)".Trim() -or
        "$($EntraUser.JobTitle)"   -ne "$($HrRecord.JobTitle)".Trim()) { return 'Mover' }
    'NoChange'
}

function Get-IamLabEntitlement {
    [CmdletBinding()]
    [OutputType([string[]])]
    param([Parameter(Mandatory)]$HrRecord, [Parameter(Mandatory)]$RoleMap)

    $result = [System.Collections.Generic.List[string]]::new()
    $result.AddRange([string[]]@($RoleMap.allEmployees))
    $dept = $RoleMap.departments.PSObject.Properties["$($HrRecord.Department)".Trim()]
    if ($dept) { $result.AddRange([string[]]@($dept.Value)) }
    foreach ($rule in $RoleMap.titleRules) {
        if ("$($HrRecord.JobTitle)" -like "*$($rule.titleContains)*") {
            $result.AddRange([string[]]@($rule.groups))
        }
    }
    $result | Sort-Object -Unique
}

function Get-IamLabManagedGroup {
    [CmdletBinding()]
    [OutputType([string[]])]
    param([Parameter(Mandatory)]$RoleMap)

    $names = @($RoleMap.allEmployees)
    foreach ($p in $RoleMap.departments.PSObject.Properties) { $names += $p.Value }
    foreach ($rule in $RoleMap.titleRules) { $names += $rule.groups }
    $names | Sort-Object -Unique
}

function New-IamLabTempPassword {
    [CmdletBinding()]
    [OutputType([string])]
    param([int]$Length = 20)

    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%*-_'.ToCharArray()
    do {
        $pw = -join (1..$Length | ForEach-Object {
            $chars[[System.Security.Cryptography.RandomNumberGenerator]::GetInt32($chars.Length)]
        })
    } until ($pw -cmatch '[A-Z]' -and $pw -cmatch '[a-z]' -and $pw -match '\d' -and $pw -match '[^A-Za-z0-9]')
    $pw
}

Export-ModuleMember -Function Get-IamLabSettings, Connect-IamLab, Get-IamLabUpn, Get-IamLabJmlAction,
    Get-IamLabEntitlement, Get-IamLabManagedGroup, New-IamLabTempPassword
