# Runbook: rotate the app-iamlab-jml certificate

| Field | Value |
| --- | --- |
| Owner | Asia Parker |
| Trigger | `Get-AppCredentialExpiry.ps1` reports CR-02 for `app-iamlab-jml`, or 180 days since the last rotation |
| Standard | Certificate lifetime no more than 180 days (CR-05); rotate when 30 days or fewer remain |
| Downtime | None: the new certificate is added before the old one is removed |
| Time | About 15 minutes |

## Steps

1. **Create the new certificate (Windows):**
   ```powershell
   $date = Get-Date -Format 'yyyyMMdd'
   $new  = New-SelfSignedCertificate -Subject 'CN=app-iamlab-jml' -CertStoreLocation 'Cert:\CurrentUser\My' `
       -KeyExportPolicy NonExportable -KeySpec Signature -KeyAlgorithm RSA -KeyLength 2048 `
       -HashAlgorithm SHA256 -NotAfter (Get-Date).AddDays(180)
   [IO.File]::WriteAllBytes("$HOME\.iamlab\app-iamlab-jml-$date.cer", $new.Export('Cert'))
   $new.Thumbprint
   ```
2. **Upload the public certificate:** Entra admin center > App registrations > app-iamlab-jml > Certificates & secrets > Upload certificate. Description: `jml-laptop-<yyyymmdd>`. Both certificates are now valid.
3. **Point the settings file at the new certificate:**
   ```powershell
   $s = Get-Content config/lab-settings.json -Raw | ConvertFrom-Json
   $s.CertificateThumbprint = $new.Thumbprint
   $s | ConvertTo-Json | Set-Content config/lab-settings.json
   ```
4. **Test with the new certificate:** `Disconnect-MgGraph; Import-Module ./modules/IamLab -Force; Connect-IamLab; ./scripts/Invoke-JmlSync.ps1 -WhatIf`. Expect `AppOnly` with 3 permissions and `1 NoChange`.
5. **Remove the old certificate** from the app registration (trash icon on its row).
6. **Delete the old certificate locally:** `Remove-Item "Cert:\CurrentUser\My\<old thumbprint>"`.
7. **Retest:** `Disconnect-MgGraph; Connect-IamLab` must still succeed, proving the old certificate is no longer needed.
8. **Record evidence:** run `Get-AppCredentialExpiry.ps1`, save its report to `grc/evidence/`, and add a row to the log below.

## Rollback

If step 4 fails, set `CertificateThumbprint` back to the old thumbprint. The old certificate stays uploaded until step 5, so nothing breaks.

## Rotation log

| Date | Old certificate (first 8) | New certificate (first 8) | Performed by | Evidence |
| --- | --- | --- | --- | --- |
| 2026-12-27 | F778B966 | 78059335 | Asia Parker | grc/evidence/rotation-jml-certificate-20261227.md |
