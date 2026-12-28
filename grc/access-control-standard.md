# Access Control Standard

| Field | Value |
| --- | --- |
| Version | 1.0 |
| Owner | Asia Parker |
| Effective | 2026-12-28 |
| Review cycle | Annual, or after a significant change to the tenant or the automation |
| Scope | The `iamlab` Microsoft Entra ID tenant: workforce and guest identities, privileged directory roles, and app registrations |

## Purpose

This standard sets testable requirements for how access is granted, changed, reviewed and removed. Each requirement names its threshold and the script, report or process that enforces or monitors it, so every statement can be checked against evidence.

## Requirements

| ID | Requirement | Enforced or monitored by |
| --- | --- | --- |
| IAM-01 | Workforce accounts are created only from an Active HR record and carry that record's `employeeId`. | `Invoke-JmlSync.ps1`; AH-04 |
| IAM-02 | Birthright access is assigned by department and job title as defined in `role-map.json`. Changes to that file require a reviewed pull request. | `role-map.json`; IAM-13 |
| IAM-03 | A terminated worker's account is disabled, sessions revoked and managed access removed in the first sync after termination, and within 24 hours. | `Invoke-JmlSync.ps1` (Leaver); AH-03 |
| IAM-04 | On transfer, access tied to the previous role is removed in the same run that grants new-role access. | `Invoke-JmlSync.ps1` (Mover) |
| IAM-05 | The tenant has 2 to 4 Global Administrators. Every privileged role holder has an MFA method registered. | AH-01, AH-02 |
| IAM-06 | Managed group memberships and privileged roles are reviewed quarterly. Removals are completed within 5 business days of the decision. | Access review campaign |
| IAM-07 | Every guest account has a sponsor and is reconfirmed at 90 days. | AH-06 |
| IAM-08 | Accounts with no sign-in for 90 days are disabled. | AH-07 (needs Entra ID P1); IAM-06 as compensating control |
| IAM-09 | Every app registration has an owner. Certificates or federated credentials are used instead of client secrets. Credential lifetime is at most 180 days, and rotation happens before 30 days remain. | CR-01 to CR-05; rotation runbook |
| IAM-10 | Automation identities hold only documented Graph permissions, and write and read duties use separate identities. | Phase 1 design; CR-06 |
| IAM-11 | Every automated change produces an audit record, retained at least 90 days. | JML audit files; workflow artifacts |
| IAM-12 | A deviation from this standard requires a recorded exception with a risk owner, an approver who isn't the requester, and an expiry of at most 6 months. | `grc/exception-register.csv`; AH-00 |
| IAM-13 | Changes to automation code and access rules merge only through a pull request with passing tests. | `ci.yml`; `protect-main` ruleset |

## Compensating controls and lab limits

| Requirement | Gap | How it is handled |
| --- | --- | --- |
| IAM-08 | Entra ID Free has no sign-in activity data, so AH-07 can't run. | The quarterly access review (IAM-06) is the compensating control. Risk R-07. |
| IAM-12 | This is a single-person lab, so the requester also approves exceptions. | Recorded as risk R-08. In production, a second person approves every exception. |
| IAM-05 | The admin account is a personal Microsoft account, so its MFA isn't visible to the tenant. | Two-step verification on the account itself is the compensating control (EXC-004). |

## Key risk indicators

| Indicator | Target | Source |
| --- | --- | --- |
| Leavers disabled in the first sync after termination | 100% | JML audit Leaver rows compared with HR feed changes |
| Open High findings older than 7 days | 0 | Hygiene and credential reports |
| Expired exceptions | 0 | AH-00 |
| App credentials within 30 days of expiry with no rotation scheduled | 0 | CR-02 |
| Access review decisions completed by the due date | 100% | Completed review file |
