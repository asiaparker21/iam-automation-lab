# Control test: IAM-03 (terminated workers lose access)

| Field | Detail |
| --- | --- |
| Control | IAM-03: a terminated worker's account is disabled, sessions revoked and managed access removed in the first sync after termination, and within 24 hours |
| Control type | Automated, preventive (`Invoke-JmlSync.ps1` Leaver action), with a detective backstop (AH-03 in `Get-AccessHygieneReport.ps1`) |
| Test period | 2026-12-01 to 2026-12-28 |
| Tested by | Asia Parker |
| Test date | 2026-12-28 |

## Test of design

*Would the control work as written?*

| Check | Result |
| --- | --- |
| The Leaver branch of `Invoke-JmlSync.ps1` disables the account, revokes sessions, then removes every group named in `role-map.json` | ✓ Confirmed by reading the code |
| An unknown HR status stops the run instead of guessing | ✓ Confirmed by the `fails closed on an unknown status` unit test |
| Leaver logic is covered by unit tests that run on every pull request | ✓ `Leaver` and `NoChange` tests in `tests/IamLab.Tests.ps1`, enforced by `ci.yml` and the `protect-main` ruleset |
| Graph errors fail the run instead of being logged as success | ✓ Added after the 2026-12-26 incident (`evidence/jml-scenario-1-incident.md`) |

**Design conclusion:** designed effectively.

## Test of operating effectiveness

*Did the control work every time during the period?*

| Step | Detail |
| --- | --- |
| Population | Every termination committed to `data/hr-feed.csv` during the period, found with `git log --since=2026-12-01 -p -- data/hr-feed.csv` filtered for added lines ending in `Terminated` |
| Population size | 1 (employee 1004) |
| Sample | All items (1 of 1) |

| Attribute tested | Evidence | Result |
| --- | --- | --- |
| A Leaver action ran in the first sync after the HR change | `evidence/jml-scenario-3-leaver.csv`: 1 Leaver row, `Success` | ✓ |
| The account is disabled | `evidence/jml-scenario-3-entra-sam-check.csv` and a live query on 2026-12-28: `AccountEnabled` = False | ✓ |
| Sessions were revoked | `SignInSessionsValidFromDateTime` set at the time of the Leaver run | ✓ |
| All managed access was removed in the same run | 3 RemoveAccess rows (all-employees, dept-engineering, app-github-users) in the same run | ✓ |
| No access remains today | Live query on 2026-12-28: 0 group memberships; `evidence/access-hygiene-verified-2026-12-28.md` shows no AH-03 | ✓ |

**Result:** 1 of 1 passed.

## Observations

| # | Observation | Risk | Response |
| --- | --- | --- | --- |
| 1 | On 2026-12-27, after the termination, Sam was added by hand to `sg-iamlab-project-apollo`, a group outside `role-map.json`. The sync does not manage that group, so only the hygiene report (AH-03) can catch it. | R-01 | Accepted by design: the detective control (AH-03) covers access granted outside the process |
| 2 | AH-03 flagged it on 2026-12-27, and it was recorded as fixed, but the after-report still showed it open. The first run of the automated reports workflow caught it on 2026-12-28, and it was removed and verified the same day. | R-10 | Process change: a finding closes only when its after-report shows 0 open |
| 3 | In the lab, the HR change was committed a few minutes after the sync ran, so the commit time can't measure the 24-hour window precisely. In production, the HR system's termination timestamp would be the start point. | — | Test limitation, noted |

## Conclusion

**Operating effectively**, with two observations. Managed access was removed in the first sync, every time. Access granted outside the process depends on the weekly hygiene report, and closing a finding now requires a clean after-report.
