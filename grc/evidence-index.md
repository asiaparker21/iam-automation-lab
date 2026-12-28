# Evidence index

Every requirement in the [Access Control Standard](access-control-standard.md) links to the files that prove it. Paths are relative to `grc/`.

**Evidence rule:** original evidence is never edited. A correction is added as a new, dated file next to the original.

## By requirement

| Requirement | Evidence | Date (UTC) | What it shows |
| --- | --- | --- | --- |
| IAM-01 | [jml-scenario-1a-joiners.csv](evidence/jml-scenario-1a-joiners.csv); [jml-scenario-1e-entra-group-counts.csv](evidence/jml-scenario-1e-entra-group-counts.csv) | 2026-12-22, 2026-12-26 | 6 accounts created from HR records; Entra group counts match the access rules |
| IAM-02 | [role-map.json](../config/role-map.json); [jml-scenario-5-drift.csv](evidence/jml-scenario-5-drift.csv); [drift-ava-added-by-hand.png](../docs/screenshots/drift-ava-added-by-hand.png) | 2026-12-26 | Access comes only from the role map; access added by hand is removed on the next sync |
| IAM-03 | [jml-scenario-3-leaver.csv](evidence/jml-scenario-3-leaver.csv); [jml-scenario-3-entra-sam-check.csv](evidence/jml-scenario-3-entra-sam-check.csv); [IAM-03.md](control-tests/IAM-03.md) | 2026-12-26, 2026-12-28 | Leaver disabled, sessions revoked, 3 groups removed in one run; control tested as operating effectively |
| IAM-04 | [jml-scenario-2-mover.csv](evidence/jml-scenario-2-mover.csv) | 2026-12-26 | Mover lost Finance access and gained Sales access in one run |
| IAM-05 | [privileged-roles.csv](evidence/privileged-roles.csv); [access-hygiene-before.md](evidence/access-hygiene-before.md); [access-hygiene-after.md](evidence/access-hygiene-after.md); [admin-two-step-on.png](../docs/screenshots/admin-two-step-on.png) | 2026-12-27 | Privileged role inventory; AH-01 and AH-02 raised, then excepted (EXC-003, EXC-004) with a compensating control |
| IAM-06 | [access-review-2026-Q4.csv](evidence/access-review-2026-Q4.csv) | 2026-12-28 | Quarterly review completed; one mis-assigned directory role removed the same day |
| IAM-07 | [access-hygiene-before.md](evidence/access-hygiene-before.md); [access-hygiene-after.md](evidence/access-hygiene-after.md) | 2026-12-27 | Guest without a sponsor flagged (AH-06), then deleted |
| IAM-08 | [access-review-2026-Q4.csv](evidence/access-review-2026-Q4.csv) | 2026-12-28 | Compensating control: every account reviewed, because sign-in data needs Entra ID P1 |
| IAM-09 | [app-credentials-before.md](evidence/app-credentials-before.md); [app-credentials-after.md](evidence/app-credentials-after.md); [app-credentials-inventory.csv](evidence/app-credentials-inventory.csv); [rotation-jml-certificate-20261227.md](evidence/rotation-jml-certificate-20261227.md); [rotate-jml-certificate.md](../docs/runbooks/rotate-jml-certificate.md) | 2026-12-27 | Legacy app flagged and deleted; 3 ownerless apps given owners; certificate rotated with zero downtime |
| IAM-10 | [app-permissions-inventory.csv](evidence/app-permissions-inventory.csv); [api-permissions-jml.png](../docs/screenshots/api-permissions-jml.png); [api-permissions-reporting.png](../docs/screenshots/api-permissions-reporting.png); [connect-iamlab-apponly.png](../docs/screenshots/connect-iamlab-apponly.png) | 2026-12-26, 2026-12-27 | Write and read duties use separate apps, each with only its documented permissions (EXC-005) |
| IAM-11 | [jml-scenario-4-idempotent.csv](evidence/jml-scenario-4-idempotent.csv); [actions-summary.png](../docs/screenshots/actions-summary.png); [scheduled-reports run](https://github.com/asiaparker21/iam-automation-lab/actions/runs/52200170434) | 2026-12-26, 2026-12-28 | Every run writes an audit record, even when nothing changes; workflow evidence kept 90 days |
| IAM-12 | [exception-register.csv](exception-register.csv) | 2026-12-27 | 5 exceptions, each with a risk owner, justification and expiry of at most 6 months (self-approved in this lab; see R-08); AH-00 reports none expired |
| IAM-13 | [ruleset.png](../docs/screenshots/ruleset.png); [ci-blocks-broken-test.png](../docs/screenshots/ci-blocks-broken-test.png); [pester-pass.png](../docs/screenshots/pester-pass.png) | 2026-12-27 | Tests gate every merge; a deliberately broken test was blocked |

## Findings and incidents

These came from the lab itself. Each one is recorded, fixed or accepted, and verified.

| Date (UTC) | Finding | Outcome | Evidence |
| --- | --- | --- | --- |
| 2026-12-26 | JML sync logged 54 group grants as `Success` when none were applied (R-09) | Root causes fixed: wrong Graph permission and error handling that missed Graph failures | [jml-scenario-1-incident.md](evidence/jml-scenario-1-incident.md); [api-permissions-jml-before.pdf](../docs/screenshots/api-permissions-jml-before.pdf); [api-permissions-jml-after.pdf](../docs/screenshots/api-permissions-jml-after.pdf) |
| 2026-12-27 | Global Administrator MFA not visible to the tenant (AH-02) | Accepted with a compensating control (EXC-004) | [admin-two-step-on.png](../docs/screenshots/admin-two-step-on.png); [exception-register.csv](exception-register.csv) |
| 2026-12-27 | 3 app registrations had no owner (CR-04) | Owners assigned or app removed | [app-credentials-before.md](evidence/app-credentials-before.md); [app-credentials-after.md](evidence/app-credentials-after.md) |
| 2026-12-28 | Leaver access recorded as fixed but still open (R-10) | Caught by the first automated run; removed and verified the same day | [access-hygiene-after.md](evidence/access-hygiene-after.md); [access-hygiene-verified-2026-12-28.md](evidence/access-hygiene-verified-2026-12-28.md); [IAM-03.md](control-tests/IAM-03.md) |
| 2026-12-28 | Access review defaulted every row to Keep and approved a mis-assigned directory role | Review redone with explicit decisions for privileged rows; role removed | [access-review-2026-Q4.csv](evidence/access-review-2026-Q4.csv) |
| 2026-12-28 | Tenant ID and domain published in the example settings file | Replaced with placeholders; history kept and residual risk accepted | [prepublication-check-2026-12-28.md](evidence/prepublication-check-2026-12-28.md) |
