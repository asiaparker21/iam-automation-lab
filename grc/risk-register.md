# Risk register

| Field | Value |
| --- | --- |
| Owner | Asia Parker |
| Last reviewed | 2026-12-28 |
| Review cycle | Quarterly, and after any incident or finding |

## How risks are scored

Likelihood (L) and impact (I) are each scored from 1 to 5. **Inherent** risk assumes no controls. **Residual** risk assumes the listed controls are working, and it is the score leadership accepts.

| Score | Likelihood | Impact |
| --- | --- | --- |
| 1 | Rare | Minimal: no effect on access or evidence |
| 2 | Unlikely | Minor: brief inconvenience, easily corrected |
| 3 | Possible | Moderate: wrong access for a short time, or a gap in evidence |
| 4 | Likely | Major: sensitive access misused, or an audit finding |
| 5 | Almost certain | Severe: tenant-wide compromise, or a breach |

| L × I | Rating |
| --- | --- |
| 1–5 | Low |
| 6–11 | Medium |
| 12–19 | High |
| 20–25 | Critical |

## Risks

| ID | Risk | Inherent L × I | Controls | Residual L × I | Treatment |
| --- | --- | --- | --- | --- | --- |
| R-01 | A terminated worker keeps access and misuses it | 4 × 5 = 20 | IAM-03, IAM-06 | 1 × 5 = 5 | Mitigate |
| R-02 | Access accumulates as people change roles (privilege creep) | 4 × 3 = 12 | IAM-04, IAM-06 | 2 × 3 = 6 | Mitigate |
| R-03 | An attacker takes over a privileged account that has no MFA | 3 × 5 = 15 | IAM-05 | 1 × 5 = 5 | Mitigate |
| R-04 | A leaked automation credential gives tenant-wide write access | 3 × 5 = 15 | IAM-09, IAM-10 | 1 × 5 = 5 | Mitigate |
| R-05 | An app credential expires unnoticed and automation stops | 4 × 3 = 12 | IAM-09 | 1 × 3 = 3 | Mitigate |
| R-06 | Bad HR data, such as a typo, disables the wrong person | 2 × 4 = 8 | Fail-closed status validation; `-WhatIf` review | 1 × 4 = 4 | Mitigate |
| R-07 | Dormant accounts go unnoticed without sign-in data | 3 × 3 = 9 | IAM-08, compensated by IAM-06 | 2 × 3 = 6 | Accept until Entra ID P1 is available |
| R-08 | One maintainer approves their own exceptions and access-rule changes | 3 × 4 = 12 | IAM-13 (tests, audit trail) | 2 × 4 = 8 | Accept: single-person lab; a second reviewer is required in production |
| R-09 | Automation records a change as successful when it failed | 3 × 5 = 15 | Graph errors stop the run; outcomes verified against Entra ID; weekly AH-03 check | 1 × 5 = 5 | Mitigate |
| R-10 | A finding is recorded as fixed without the fix being verified | 3 × 4 = 12 | IAM-12; weekly scheduled reports; after-report must show 0 open before closure | 2 × 4 = 8 | Mitigate |
| R-11 | Admin sign-ins build up broad delegated permissions over time | 3 × 4 = 12 | Request only the scopes a task needs; revoke setup-only permissions afterward; MFA on the admin account | 2 × 4 = 8 | Mitigate |

## Risks added from real findings

These three came from the lab itself, not from planning, which is how a register stays current.

| Risk | Found | What happened |
| --- | --- | --- |
| R-09 | 2026-12-26 | The JML sync logged 54 group grants as `Success` when none were applied. See `grc/evidence/jml-scenario-1-incident.md`. |
| R-10 | 2026-12-28 | AH-03 (a terminated user in `sg-iamlab-project-apollo`) was recorded as fixed in Phase 3, but the after-report still showed it open. The first run of the automated reports workflow caught it, and it was fixed and verified the same day. |
| R-11 | 2026-12-27 | Interactive sign-ins carried `Group.ReadWrite.All` and `Application.ReadWrite.All` left over from setup tasks. |
