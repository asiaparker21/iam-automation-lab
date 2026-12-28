# IAM Automation Lab: identity lifecycle and governance for Microsoft Entra ID

[![ci](https://github.com/asiaparker21/iam-automation-lab/actions/workflows/ci.yml/badge.svg)](https://github.com/asiaparker21/iam-automation-lab/actions/workflows/ci.yml)
[![scheduled-reports](https://github.com/asiaparker21/iam-automation-lab/actions/workflows/scheduled-reports.yml/badge.svg)](https://github.com/asiaparker21/iam-automation-lab/actions/workflows/scheduled-reports.yml)

Joiner/mover/leaver provisioning, access hygiene reporting and app credential monitoring for Microsoft Entra ID. Built in PowerShell on Microsoft Graph, tested in CI, run weekly by GitHub Actions with no stored secrets, and governed by a GRC package mapped to NIST 800-53, SOC 2, PCI DSS, SOX ITGCs and HIPAA.

## What it does

| Component | Outcome |
| --- | --- |
| [Invoke-JmlSync.ps1](scripts/Invoke-JmlSync.ps1) | Makes Entra ID match the HR feed: creates joiners, swaps access for movers, disables leavers and revokes their sessions, and logs every change |
| [Get-AccessHygieneReport.ps1](scripts/Get-AccessHygieneReport.ps1) | Weekly findings on privileged roles, MFA gaps, leftover access, guests and expired exceptions |
| [Get-AppCredentialExpiry.ps1](scripts/Get-AppCredentialExpiry.ps1) | Flags expiring secrets and certificates, ownerless apps and high-impact Graph permissions |
| [New-AccessReviewCampaign.ps1](scripts/New-AccessReviewCampaign.ps1) | Builds a quarterly user access review, with privileged access defaulting to Remove |
| [grc/](grc/evidence-index.md) | Access control standard, risk register, control matrix, exceptions, control test and evidence index |

## Architecture

```mermaid
flowchart LR
    HR["data/hr-feed.csv"] --> JML["Invoke-JmlSync.ps1"]
    RM["config/role-map.json"] --> JML
    JML -->|"certificate auth, write app"| G[("Microsoft Graph")]
    GH["GitHub Actions, weekly"] -->|"OIDC, no secret, read-only app"| G
    G --> E["Entra ID users, groups, roles, apps"]
    GH --> R["Hygiene and credential reports"]
    JML --> A["Audit record per run"]
    R --> EV["grc/evidence"]
    A --> EV
    EV --> IDX["Evidence index and control matrix"]
```

## Security design

- **Least privilege, split duties:** `app-iamlab-jml` holds the 3 write permissions the sync needs. A separate read-only app, `app-iamlab-reporting`, runs the reports.
- **No stored secrets:** certificate auth on the admin workstation. In CI, OIDC workload identity federation, trusted only from this repo's `main` branch.
- **Fails closed:** an unknown HR status or duplicate employee ID stops the run, and every Graph error stops the script instead of being logged as success.
- **Idempotent:** a second run with no HR changes makes no changes.
- **Redacted output:** published reports replace domain names and external account names before upload.
- **Protected `main`:** changes arrive only by pull request, the Pester tests must pass, and force pushes are blocked.

## What the lab caught

Each of these was found by the lab itself, fixed, and recorded as a risk with evidence.

| Finding | What changed |
| --- | --- |
| The first JML run logged every group grant as `Success` when none had been applied | Fixed the Graph permission and made every Graph error stop the run. [Incident write-up](grc/evidence/jml-scenario-1-incident.md), risk R-09 |
| A leaver's access was recorded as removed but was still open | The first automated report run flagged it; access removed and re-verified the same day. [Verified report](grc/evidence/access-hygiene-verified-2026-12-28.md), risk R-10 |
| The first access review defaulted every row to Keep and approved a mis-assigned directory role | Privileged rows now default to Remove; the role was removed. [Access review](grc/evidence/access-review-2026-Q4.csv) |

## Governance

- [Access Control Standard](grc/access-control-standard.md): 13 testable requirements with key risk indicators
- [Control matrix](grc/control-matrix.md): each requirement mapped to NIST 800-53, SOC 2, PCI DSS, SOX ITGCs and HIPAA
- [Risk register](grc/risk-register.md): 11 risks with inherent and residual scores
- [Exception register](grc/exception-register.csv): every accepted gap has an owner, a compensating control and an expiry
- [Control test IAM-03](grc/control-tests/IAM-03.md): leaver control tested for design and operating effectiveness
- [Evidence index](grc/evidence-index.md): one click from each requirement to its proof

## Results

![Weekly report summary in GitHub Actions](docs/screenshots/actions-summary.png)

*The first automated report run, Dec 28. It caught AH-03: a leaver still in a project group after that access was recorded as removed. Fixed and re-verified the same day (R-10).*

## Run it yourself

1. In an Entra ID tenant (Free works), create the security groups named in [role-map.json](config/role-map.json).
2. Register `app-iamlab-jml` with `User.ReadWrite.All`, `GroupMember.ReadWrite.All` and `User.RevokeSessions.All`, and upload a certificate. Register `app-iamlab-reporting` with the read-only permissions in [app-permissions-inventory.csv](grc/evidence/app-permissions-inventory.csv).
3. Copy [lab-settings.example.json](config/lab-settings.example.json) to `config/lab-settings.json` and fill it in. That file is ignored by Git.
4. Preview the sync without changing anything:

```powershell
Import-Module ./modules/IamLab
Connect-IamLab
./scripts/Invoke-JmlSync.ps1 -WhatIf
Invoke-Pester ./tests
```

## What I'd change in production

- Use Microsoft Entra ID Governance (lifecycle workflows, access reviews, PIM) where licensed, and keep scripts for the gaps.
- Drive joiners from the HR system's API instead of a CSV.
- Open a ServiceNow ticket for each High finding.
- Require a second reviewer on every pull request (risk R-08).

## Lab limits

Runs on Entra ID Free, so checks that need P1 are covered by compensating controls. With a single maintainer, exceptions and pull requests are self-approved; this is recorded as an accepted risk. All HR data is fictional.
