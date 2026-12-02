# Contributing

Thanks for considering a contribution. This kit decides who can sign in
to a company's AWS accounts and what nobody in them can do. Other people
will apply it to real organizations, so please weigh changes accordingly.

## Ground rules

- **Never weaken a guardrail by default.** A looser setting goes behind
  an off-by-default variable whose description explains the trade-off.
  `terraform test` asserts the defaults.

- **Never add a fixed monthly cost by default.** This kit is for
  startups. NAT gateways, interface endpoints, Config recorders and the
  like are opt-in, and their price goes in the variable description and
  in `docs/cost.md`.

- **Check AWS documentation, don't rely on memory.** Which condition keys
  exist, which actions are global, what an SCP can and cannot see: link
  the AWS page in the PR description. Several decisions here exist because
  the obvious assumption was wrong.

- **Be honest about limits.** If AWS cannot do something, say so in the
  module README and `docs/limitations.md`, and say what the workaround
  costs.

- **Never claim compliance.** "Supports SOC 2 evidence", never "SOC 2
  compliant". No template is compliant on someone's behalf.

- **Explain every wildcard and every skip.** A `Resource: "*"` needs a
  comment saying why it is unavoidable. So does every `.trivyignore`
  entry and every Checkov skip.

- **Keep modules standalone.** Plain Terraform, the AWS provider only,
  copyable into another repo.

## Development

Nothing below needs AWS credentials.

```sh
make fmt              # format
make check            # fmt-check, validate, terraform test
make check TF=tofu    # the same with OpenTofu
make lint             # tflint, yamllint
make scan             # trivy, checkov
make docs             # regenerate module input/output tables (terraform-docs)
```

Every module with behaviour has a `tests/` directory with
`terraform test` files against `mock_provider`. Add an assertion for
anything you add.

## Pull requests

1. **One concern per PR.** The module split is a good guide.
2. **Update the docs in the same PR**: the module README, and `docs/` if
   a decision or limit changed.
3. **Add or update a test.**
4. **Say what you tested against**: `make check`, and whether you applied
   it to a real sandbox organization.
5. **CI must pass.** `validate.yml` needs no AWS credentials and never
   will.

### Commit messages

[Conventional Commits](https://www.conventionalcommits.org/):
`feat:`, `fix:`, `docs:`, `test:`, `ci:`, `chore:`. Say what changed and
why. The why matters more here.

## Good first contributions

- **A `security-services` module** that enables GuardDuty, Security Hub
  and IAM Access Analyzer org-wide with a delegated administrator, off by
  default, with the cost stated.
- **A tag policy** in the guardrails module for `environment` and
  `owner` keys.
- **A `budgets` module**: a monthly AWS Budget per account with alerts to
  an email or Slack.
- **Alternate contacts** (billing, operations, security) set centrally
  with `aws_account_alternate_contact`.

## Reporting bugs vs. security issues

Regular bugs: open a GitHub issue.

Security issues, such as a guardrail that silently fails to apply or a
way around the log bucket's deletion deny: see [SECURITY.md](SECURITY.md).
Please do not open a public issue.
