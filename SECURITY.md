# Security Policy

## Supported versions

This project ships as Terraform source, not as a running service. Security
fixes land on `main` and are called out in [CHANGELOG.md](CHANGELOG.md).
Pull the fix and re-apply.

## Reporting a vulnerability

**Please do not open a public GitHub issue for a security vulnerability.**

Preferred: GitHub's private vulnerability reporting for this repository
(**Security** tab → **Report a vulnerability**).

Alternative: email **security@usejetone.com** with a description, its
impact, steps to reproduce (a minimal tfvars diff is ideal), and any
suggested fix.

We aim to acknowledge within 5 business days and to agree a disclosure
timeline with you before any public write-up.

## What counts as a security issue here

**In scope:**

- A guardrail this project claims to apply that silently does not: an
  SCP statement that does not deny what its Sid says, a condition key
  that does not exist, a principal pattern that exempts more than
  documented.
- A way to delete or alter organization trail logs from a member account
  or from the trail's own write path.
- A default that grants more access than documented (a permission set,
  an assignment to a user rather than a group, a bucket or key policy
  broader than shown).
- Anything that puts credentials, account emails or secrets into
  Terraform outputs, logs or CI artefacts.
- A CI change that lets a pull request reach AWS credentials.

**Out of scope** (please use regular issues):

- Limitations documented in [docs/limitations.md](docs/limitations.md),
  in particular that SCPs do not apply to the management account.
- Settings you turned off or loosened from the defaults.
- The off-by-default guardrails being off by default.

## Our own security posture

- **No AWS credentials in CI.** `validate.yml` has `contents: read` and no
  `id-token`; every test runs against mocked providers.
- **GitHub Actions are pinned by commit SHA**, with the version in a
  trailing comment.
- **Trivy is pinned and checksum-verified** before it runs; Checkov is
  pinned by version.
- **The AWS provider is pinned** with an upper bound.
