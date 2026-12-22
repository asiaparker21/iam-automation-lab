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

Export-ModuleMember -Function Get-IamLabSettings, Connect-IamLab