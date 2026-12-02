## What this changes

<!-- One or two sentences. The "why" matters more than the "what". -->

## Why

<!-- For an SCP or IAM change, link the AWS documentation page. Several
decisions here exist because the obvious assumption was wrong. -->

## Checklist

- [ ] No guardrail weakened by default (a looser setting goes behind an
      off-by-default variable with the trade-off in its description)
- [ ] No new fixed monthly cost on by default (NAT, interface endpoints,
      per-account recorders); if there is one, it is stated in the
      variable description and `docs/cost.md`
- [ ] Any new `Resource: "*"` or broad action has a comment saying why
- [ ] Any new `.trivyignore` entry or Checkov skip carries its reason
- [ ] Docs updated in this PR (module README, `docs/` if a decision changed)
- [ ] A `terraform test` assertion covers it

## What I tested

- [ ] `make check`
- [ ] `make check TF=tofu`
- [ ] `make lint` / `make scan`
- [ ] Applied against a real sandbox organization — which modules:
