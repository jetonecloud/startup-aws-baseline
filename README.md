# startup-aws-baseline

The AWS setup a startup should have before its second engineer gets
production access, as Terraform you can read in an afternoon.

- **AWS Organizations** with a small OU tree and one account per
  environment, so a mistake in staging cannot touch production.
- **IAM Identity Center** for sign-in: one login page, credentials that
  expire, access by group, and no IAM users.
- **Service control policies** that stop the expensive mistakes in every
  account at once: no root user, no leaving the org, no turning off the
  audit trail or GuardDuty, no resources outside your regions.
- **One CloudTrail trail for the whole organization**, written to a log
  archive account that nobody in a workload account can reach or delete.
- **A VPC that needs no NAT gateway** for most workloads, and so costs
  nothing a month until you decide otherwise.

It's open source (Apache-2.0), it runs with your credentials in your
accounts, and it is tested with Terraform and OpenTofu.

## What this is, and what it is not

It **is** the first layer: accounts, sign-in, guardrails, audit, network.
Every piece is a plain Terraform module with no wrapper, no code
generation, and no dependency on anything but the AWS provider.

It is **not** AWS Control Tower or a full landing zone. There is no
account vending machine, no Config conformance packs, no Security Hub
standards, no Transit Gateway. Those are good, and they are also how a
five-person company ends up with a $400 monthly bill for compliance
tooling nobody reads. Add them when you need them; this baseline does not
get in the way. [`docs/design.md`](docs/design.md) explains each choice.

## Getting started

Prerequisites: an AWS account that will become the **management
account** (it pays the bill and should run nothing else), Terraform ≥ 1.7
or OpenTofu ≥ 1.7, and admin credentials for that account.

```sh
git clone https://github.com/jetonecloud/startup-aws-baseline.git
cd startup-aws-baseline/terraform/examples/management-account

cp terraform.tfvars.example terraform.tfvars
$EDITOR terraform.tfvars          # account emails, regions, who gets what

terraform init
terraform apply -target=module.organization   # the org and the accounts
terraform apply                                # guardrails, trail
```

Then enable **IAM Identity Center** in the console (AWS has no API for
that step), set `identity_center_enabled = true`, and apply again. Add
people to the `aws-admins` / `aws-engineers` / `aws-readonly` /
`aws-billing` groups, or point the module at groups synced from Google
Workspace, Okta or Entra ID.

For each workload account, build its VPC:

```sh
cd ../workload-vpc
cp terraform.tfvars.example prod.tfvars
$EDITOR prod.tfvars
terraform init && terraform apply -var-file=prod.tfvars
```

Already have an organization? Read
[`docs/adopting-an-existing-org.md`](docs/adopting-an-existing-org.md)
first; there is an order that avoids locking anyone out.

## Modules

| Module | Runs in | What it does |
|---|---|---|
| [`organization`](terraform/modules/organization) | management | Org, OU tree, member accounts. Never closes an account. |
| [`guardrails`](terraform/modules/guardrails) | management | Baseline SCP, region fence, deny-all for retired accounts. |
| [`identity-center`](terraform/modules/identity-center) | management | Permission sets, groups, group-only assignments. |
| [`org-cloudtrail`](terraform/modules/org-cloudtrail) | management + log archive | Org-wide trail into a locked-down, encrypted bucket. |
| [`vpc`](terraform/modules/vpc) | each workload account | Dual-stack VPC, gateway endpoints, egress-only IPv6, NAT opt-in. |

Each module's README has its inputs, outputs and the AWS caveats that
matter for it.

## Why no NAT gateway

A NAT gateway costs about $33 a month per availability zone before it
moves a byte, and $0.045 for every GB it does. Most of what goes through
it in a startup's VPC is traffic to S3, DynamoDB, ECR and CloudWatch,
none of which needs the internet.

The `vpc` module sends S3 and DynamoDB through gateway endpoints (free),
the rest of the internet over IPv6 through an egress-only gateway (free),
and lets you add interface endpoints for the AWS APIs you call. It
outputs `estimated_fixed_monthly_cost_usd` so the cost of each change is
in the plan. When something you depend on is IPv4-only, set
`nat_mode = "single"`. [`docs/no-nat.md`](docs/no-nat.md) shows how to
find out before production does.

## What it costs

| Piece | Monthly, typical startup |
|---|---|
| Organizations, OUs, SCPs, Identity Center | $0 |
| Organization trail (management events) | $0 for the trail; a few dollars of S3 and KMS |
| VPC with default settings | $0 fixed; flow logs of rejected traffic are usually cents |
| Each interface endpoint | ~$7.30 per AZ |
| NAT, if you turn it on | ~$33 per gateway, plus data |

Details and the things that make these numbers wrong are in
[`docs/cost.md`](docs/cost.md).

## The limitations you need to know

- **SCPs never apply to the management account.** That is how AWS works.
  Keep the management account empty of workloads and give very few people
  access to it.
- **Identity Center has to be enabled by hand**, once, and its region
  cannot be changed afterwards without deleting it.
- **Terraform state for the management account is the keys to the
  organization.** Store it in a locked-down bucket and treat read access
  to it as admin access.
- **Removing an account from Terraform does not close it.** That is
  deliberate. Move it to `Suspended`, then close it in the console.

The full list, with workarounds, is in
[`docs/limitations.md`](docs/limitations.md).

## Development

Nothing here needs AWS credentials.

```sh
make check            # fmt-check, validate, terraform test
make check TF=tofu    # the same with OpenTofu
make lint             # tflint, yamllint
make scan             # trivy, checkov
make docs             # regenerate module input/output tables
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for the rules, especially around
SCPs and anything that adds a monthly cost.

## Who maintains this

[Jet1](https://jetonecloud.com) is a managed DevOps team: we run
deploys, AWS and on-call for startups under an SLA. This is the baseline
we start from. If you would rather have someone set it up in your
accounts and keep it running, [book a 20-minute technical
review](https://jetonecloud.com/book).

## License

Apache-2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
