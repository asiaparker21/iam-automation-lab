## App credential report, 2026-12-27 21:47 UTC

Credentials tracked: **3**. Open findings: **7**. Excepted: **2**.

| Check | Severity | App | Detail | Status |
| --- | --- | --- | --- | --- |
| CR-02 | High | app-iamlab-demo-legacy | Secret 'legacy-7day' expires in 6 days; rotate now | Open  |
| CR-03 | Medium | app-iamlab-demo-legacy | Uses 2 client secret(s); prefer a certificate or federated credential | Open  |
| CR-04 | Medium | Okta | No owner; no one is accountable for rotation or review | Open  |
| CR-04 | Medium | app-iamlab-jml | No owner; no one is accountable for rotation or review | Open  |
| CR-04 | Medium | app-iamlab-demo-legacy | No owner; no one is accountable for rotation or review | Open  |
| CR-04 | Medium | app-iamlab-reporting | No owner; no one is accountable for rotation or review | Open  |
| CR-05 | Low | app-iamlab-demo-legacy | Secret 'legacy-2yr' lifetime is 730 days; standard maximum is 180 | Open  |
| CR-06 | Medium | app-iamlab-jml | Holds User.ReadWrite.All; confirm it is still required | Excepted EXC-005 |
| CR-06 | Medium | app-iamlab-jml | Holds GroupMember.ReadWrite.All; confirm it is still required | Excepted EXC-005 |
