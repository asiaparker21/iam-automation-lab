## Access hygiene report, 2026-12-27 21:26 UTC

Open findings: **2**. Excepted: **4**. Privileged assignments: **1**.

| Check | Severity | Object | Detail | Status |
| --- | --- | --- | --- | --- |
| AH-03 | Medium | sam.nguyen@<domain> | Disabled but still in 1 group(s): sg-iamlab-project-apollo | Open  |
| AH-06 | Low | <guest>#EXT#@<domain> | Guest account is 0 days old; sponsor must confirm it is still needed | Open  |
| AH-01 | High | Global Administrator | Count is 1; standard requires 2 to 4 | Excepted EXC-003 |
| AH-02 | High | <admin>#EXT#@<domain> | Holds Global Administrator with no MFA method registered | Excepted EXC-004 |
| AH-04 | Medium | <admin>#EXT#@<domain> | Enabled member account with no employeeId (not sourced from HR) | Excepted EXC-001 |
| AH-05 | Low | jordan.reyes@<domain> | Enabled employee has no manager to review their access | Excepted EXC-002 |
