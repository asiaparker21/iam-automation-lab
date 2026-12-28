# Pre-publication check, 2026-12-28

Before the repo was shared publicly, every commit in every branch was searched for credential files, the real settings file and tenant-specific values.

| Check | Result |
| --- | --- |
| Certificate or key files (`.pfx`, `.cer`, `.key`, `.pem`) in any commit | None |
| `config/lab-settings.json` tracked by Git | No |
| Tenant ID or tenant domain in any text file, in any commit | Found in `config/lab-settings.example.json`, in every commit since the file was added in Phase 1 |

## Finding

The example settings file was created by copying the real one, so it published the lab tenant's ID and its initial domain. It never held a credential: the certificate's private key stays on the admin workstation, and CI signs in with OIDC, which uses no secret.

## Response

- Replaced every tenant-specific value with a placeholder on `main`.
- Kept history unchanged. Rewriting it would change the commit IDs that existing evidence cites, and GitHub keeps old commits reachable through pull requests unless GitHub Support removes them.
- Residual risk accepted. A tenant ID and domain are identifiers, not credentials. They help an attacker aim phishing or password spraying at the tenant, which two-step verification on the admin account (EXC-004) and certificate-only app sign-in reduce.

## Lesson

An example file is published code. Build it from placeholders, never by copying the real file, and repeat this search before every release.
