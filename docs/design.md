# Design decisions

Each section is a choice this kit makes, why, and what you give up.

## Organizations with a small OU tree, not Control Tower

Control Tower is AWS's managed landing zone. It is a good product, and it
brings Config recorders and rules in every account and region, a
CloudFormation-driven account factory, and its own drift model that
fights hand-made changes. For a company with five engineers, the Config
bill alone can exceed everything else in this kit, and the abstractions
cost more to understand than the accounts they manage.

This kit uses plain Organizations resources. If you later move to
Control Tower, it can enroll an existing organization; the OU names here
(`Security`, `Workloads`, `Sandbox`) are deliberately close to its
defaults.

## Two OU levels at most

SCPs inherit down the tree, and the effective policy for an account is
the intersection of every SCP on the path to it. Two levels is the
deepest a person can reason about during an incident. The `organization`
module refuses a third.

## One account per environment

The account is AWS's only hard isolation boundary. IAM policies inside
one account that try to separate prod from staging are the most common
source of "staging deleted prod" stories. Separate accounts also make
the bill readable per environment for free.

## Guardrails as SCPs, not as IAM policies

An IAM policy can be edited by anyone with IAM rights in that account,
which in a startup is everyone with AdministratorAccess. An SCP can only
be changed from the management account. The guardrails module puts the
controls that must survive a compromised admin there: no root user, no
leaving the organization, no stopping CloudTrail, GuardDuty or Config,
no disabling default EBS encryption or the account public access block.

Two guardrails are off by default: denying IAM users/access keys, and
requiring IMDSv2. Both are right for a new organization, and both break
real tools if turned on blind. The management-account example turns
IMDSv2 on.

## An exemption list, kept short

The "protect" statements exempt `OrganizationAccountAccessRole` and the
Identity Center AdministratorAccess role, so the baseline can still be
changed. Without an exemption, nobody could ever update a trail or
GuardDuty setting in a member account. The root-user deny has no
exemption. The region fence exempts global services by `NotAction`,
following AWS's documented example.

## Identity Center with groups, never users

Credentials from Identity Center expire, sign-in has MFA, and access is
revoked in one place. Assignments go to groups only, so joining or
leaving the company is a change in your identity provider, not a
Terraform run and not a pull request.

Session lengths are inverted from what people ask for: one hour for
admin, eight for read-only. The role that can do damage is the one that
times out.

## The trail in the management account, the logs elsewhere

An organization trail can only be created from the management account
(or a delegated administrator). Its logs go to a bucket in a separate
log archive account so that an attacker with admin in a workload account,
or in the management account's day-to-day roles, cannot delete the
evidence. The bucket policy denies object deletion to every principal;
only the lifecycle rule removes logs, on the schedule you set.

## A VPC without NAT by default

See [no-nat.md](no-nat.md). The short version: gateway endpoints and IPv6
egress cover most of what a startup's private workloads need, for free,
and NAT is one variable away when they do not.

## No wrapper, no generator

Every module is plain Terraform with one provider. You can copy one into
your own repo and keep it without this project. That is the test for
anything added here.
