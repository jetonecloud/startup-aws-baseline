# startup-aws-baseline

The AWS setup a startup should have before its second engineer gets production
access, as plain Terraform modules.

- **AWS Organizations** with one account per environment.
- **IAM Identity Center** for sign-in: no IAM users, access by group.
- **Service control policies**: no root user, no leaving the org, no turning
  off the audit trail, no resources outside your regions.
- **One CloudTrail trail for the whole organization**, in a log archive
  account that workload accounts can't touch.
- **A VPC with no NAT gateway**, so it costs nothing until you need one.

It is not AWS Control Tower or a full landing zone.
[`docs/design.md`](docs/design.md) explains each choice.

## Getting started

You need Terraform or OpenTofu 1.7+ and admin credentials for the account that
will be the management account.

```sh
git clone https://github.com/jetonecloud/startup-aws-baseline.git
cd startup-aws-baseline/terraform/examples/management-account

cp terraform.tfvars.example terraform.tfvars
$EDITOR terraform.tfvars

terraform init
terraform apply -target=module.organization   # the org and the accounts
terraform apply                                # guardrails, trail
```

Then enable IAM Identity Center in the console (AWS has no API for this), set
`identity_center_enabled = true`, and apply again.

For each workload account, build its VPC:

```sh
cd ../workload-vpc
cp terraform.tfvars.example prod.tfvars
$EDITOR prod.tfvars
terraform init && terraform apply -var-file=prod.tfvars
```

Already have an organization? Read
[`docs/adopting-an-existing-org.md`](docs/adopting-an-existing-org.md) first.

## Modules

| Module | What it does |
|---|---|
| [`organization`](terraform/modules/organization) | Org, OUs, member accounts. Never closes an account. |
| [`guardrails`](terraform/modules/guardrails) | Baseline SCP, region fence, deny-all for retired accounts. |
| [`identity-center`](terraform/modules/identity-center) | Permission sets, groups, assignments. |
| [`org-cloudtrail`](terraform/modules/org-cloudtrail) | Org-wide trail into a locked, encrypted bucket. |
| [`vpc`](terraform/modules/vpc) | Dual-stack VPC, gateway endpoints, optional NAT. |

Each module's README lists its inputs and outputs.

## Good to know

- The default setup costs close to $0 a month. See [`docs/cost.md`](docs/cost.md)
  and [`docs/no-nat.md`](docs/no-nat.md).
- SCPs never apply to the management account. Keep it empty of workloads.
- The management account's Terraform state is as sensitive as admin access.
- Removing an account from Terraform does not close it.

More in [`docs/limitations.md`](docs/limitations.md).

## Development

No AWS credentials needed.

```sh
make check    # format, validate, test (add TF=tofu for OpenTofu)
make lint
make scan
```

## More

[CONTRIBUTING.md](CONTRIBUTING.md) · [SECURITY.md](SECURITY.md) ·
Apache-2.0, see [LICENSE](LICENSE).

Maintained by [Jet1](https://jetonecloud.com), a managed DevOps team.
[Book a 20-minute technical review](https://jetonecloud.com/book).
