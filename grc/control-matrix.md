# Control matrix

Each requirement in the [Access Control Standard](access-control-standard.md) is mapped to five frameworks and to the evidence that shows it working.

## Read this first

- **These mappings are professional judgment, not an auditor's attestation.** They show where each requirement supports a framework's intent.
- **A dash (—) means no clean match.** That is more honest than forcing a weak one.
- **Versions used:** NIST SP 800-53 Rev. 5; AICPA SOC 2 Trust Services Criteria; PCI DSS v4.0.1; common SOX IT general control (ITGC) categories; HIPAA Security Rule (45 CFR Part 164, Subpart C).

## Matrix

| ID | NIST 800-53 Rev. 5 | SOC 2 | PCI DSS 4.0.1 | SOX ITGC | HIPAA Security Rule | Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| IAM-01 | AC-2, IA-4 | CC6.2 | 8.2.4 | User provisioning | 164.308(a)(4)(ii)(C) | `evidence/jml-scenario-1a-joiners.csv`; AH-04 in hygiene reports |
| IAM-02 | AC-2, AC-6 | CC6.3 | 7.2.1, 7.2.2 | User provisioning | 164.308(a)(4)(ii)(B) | `config/role-map.json` and its pull request history |
| IAM-03 | PS-4, AC-2(3) | CC6.2 | 8.2.5 | Timely termination | 164.308(a)(3)(ii)(C) | `evidence/jml-scenario-3-leaver.csv`; `evidence/jml-scenario-3-entra-sam-check.csv`; `control-tests/IAM-03.md` |
| IAM-04 | PS-5, AC-2 | CC6.3 | 8.2.4 | Access modification | 164.308(a)(4)(ii)(C) | `evidence/jml-scenario-2-mover.csv` |
| IAM-05 | AC-6(5), IA-2(1) | CC6.1 | 8.4.1 | Privileged access | 164.312(d) | `evidence/privileged-roles.csv`; `evidence/access-hygiene-*.md`; EXC-003, EXC-004 |
| IAM-06 | AC-2, AC-6(7) | CC6.2, CC6.3 | 7.2.4 | User access review | 164.308(a)(4) | `evidence/access-review-2026-Q4.csv` |
| IAM-07 | AC-2 | CC6.2 | — | User access review | — | AH-06 in `evidence/access-hygiene-before.md` and `-after.md` |
| IAM-08 | AC-2(3) | CC6.2 | 8.2.6 | Dormant accounts | — | `evidence/access-review-2026-Q4.csv` (compensating control) |
| IAM-09 | IA-5, IA-5(2), CM-8 | CC6.1 | 8.6.3, 7.2.5 | Service accounts | 164.308(a)(5)(ii)(D) | `evidence/app-credentials-before.md`, `-after.md`, `-inventory.csv`; `evidence/rotation-jml-certificate-20261227.md` |
| IAM-10 | AC-5, AC-6, IA-5(7) | CC6.1, CC6.3 | 7.2.5, 8.6.2 | Privileged access | 164.312(a)(1) | `evidence/app-permissions-inventory.csv`; `docs/screenshots/api-permissions-*`; EXC-005 |
| IAM-11 | AU-11, AU-12, AC-2(4) | CC7.2 | 10.2 | Change evidence | 164.312(b) | `evidence/jml-scenario-*.csv`; `scheduled-reports` workflow artifacts |
| IAM-12 | RA-7, CA-7 | CC3.2 | — | — | 164.308(a)(1)(ii)(B) | `exception-register.csv`; AH-00 in hygiene reports |
| IAM-13 | CM-3, SA-11 | CC8.1 | 6.5.1 | Program change management | — | `docs/screenshots/ruleset.png`; `docs/screenshots/ci-blocks-broken-test.png`; merged pull requests |

## Coverage

| Framework | Requirements mapped | Not mapped |
| --- | --- | --- |
| NIST 800-53 Rev. 5 | 13 of 13 | — |
| SOC 2 | 13 of 13 | — |
| PCI DSS 4.0.1 | 11 of 13 | IAM-07, IAM-12 |
| SOX ITGC | 12 of 13 | IAM-12 |
| HIPAA Security Rule | 10 of 13 | IAM-07, IAM-08, IAM-13 |

Paths in the Evidence column are relative to `grc/` unless they start with `config/` or `docs/`.
