# Limitations

Things this kit cannot do, or does not try to, and what to do instead.

## AWS limits

1. **SCPs do not apply to the management account.** No policy you
   write changes that. Run nothing there, give two or three people access,
   and protect its root user with hardware MFA.

2. **IAM Identity Center cannot be enabled through an API.** Enable it in
   the console, once. Its home region is fixed after that; moving it means
   deleting the instance and every assignment.

3. **Account creation is slow and quota-limited.** A new organization
   can create a small number of accounts before AWS asks you to request a
   quota increase. Each account takes minutes.

4. **Closing an account is a console action with consequences.** A closed
   account can be reopened for 90 days; after that it is gone and its
   email address can never be used for another account. This kit never
   closes accounts.

5. **SCPs have a 5,120-character limit and five per target.** The
   baseline uses at most two per target (baseline and regions) and a test
   checks the size with every option on. Adding many custom statements
   to the baseline will hit the limit; put them in a separate SCP.

6. **The region fence cannot list every global action.** It follows AWS's
   documented `NotAction` example plus Identity Center and billing. A new
   global service may need adding before it works in member accounts.

## Choices this kit makes

7. **No AWS Config, GuardDuty or Security Hub.** They are worth having and
   they are not free; enabling them org-wide is a decision about budget.
   The guardrails stop them being turned off once you turn them on.

8. **No account vending.** Accounts are a map in a tfvars file. Fine for
   ten accounts; for a hundred, look at Control Tower's Account Factory
   for Terraform.

9. **No networking between accounts.** No Transit Gateway, no peering.
   CIDRs in the examples do not overlap so you can add either later.

10. **The org-cloudtrail module cannot be validated on its own** because
    it takes an aliased provider. The management-account example and
    `terraform test` cover it.

11. **The first apply is two steps.** The trail's bucket lives in an
    account the same configuration creates, and the provider that reaches
    into it needs that account's ID.
