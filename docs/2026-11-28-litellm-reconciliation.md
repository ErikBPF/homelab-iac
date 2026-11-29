# LiteLLM keys updated and model reconciliation prepared

The three subscription keys now have $250 daily budgets, and twelve known keys
match their inspected model permissions. All seven Terraform key units returned
zero-change plans on the inspected revision. Model retirement is prepared only: the live catalog still
contains 43 deployments across 34 aliases, while current IaC declares 16.

## Outcome and scope

Work is based on `origin/main` at
`13c6e37e07df975cfa8bdb70ba06bf807001eef4`, in branch
`ops/litellm-reconcile-20261128`. The original checkout was behind main and has
unrelated edits; those edits were preserved. Encrypted operator credentials were
read in memory. Credentials, key fingerprints, raw state, and raw plan JSON are
excluded from these receipts.

The PR was rebased onto subsequent main commit `6daca2d`, which adds HA access to
Flash Next. That change is preserved; its [apply and handoff remain pending](2026-11-28-ha-flash-next-key.md).
The earlier clean-plan receipts describe inspected revision `13c6e37`, not this
later grant. The budget and key contract tests passed again after rebase.

OpenCode (`opencode-20260713`), OCR, and Hermes each read back
`max_budget = 250`, `budget_duration = "1d"`. Other key budgets are unchanged.
The subscription script now reconciles these limits with permissions; additive
grant/revoke actions preserve budgets. The OCR Terragrunt unit declares the same
daily window.

Seven drifting allowlists were repaired: Cognee and its green key, HA and its
green key, DeepSeek harness, the original Pala Note key, and voice dictation.
Including already-correct keys, twelve policies were verified. Ten keys changed
in total: seven permission updates and three budget updates. No key was created,
rotated, revoked, or deleted. Five reviewed saved key plans then aligned state
with the verified live settings.

## Evidence and limits

- [Live inventory](receipts/2026-11-28-litellm-reconciliation/inventory.md): all
  43 deployment IDs were still present at final readback.
- [Model plan](receipts/2026-11-28-litellm-reconciliation/model-plan.json):
  **0 add, 0 change, 16 destroy**, with 16 desired deployments unchanged.
- [Key updates](receipts/2026-11-28-litellm-reconciliation/key-updates.json),
  [saved applies](receipts/2026-11-28-litellm-reconciliation/key-state-applies.json),
  [seven clean plans](receipts/2026-11-28-litellm-reconciliation/key-final-plans.json),
  and [final live readback](receipts/2026-11-28-litellm-reconciliation/final-readback.json).
- The budget regression first failed with
  `AssertionError: budget-only drift must trigger an update`; the revised script
  passed budget drift, idempotence, concurrent-edit, and grant-preservation checks.
  All eight key contracts, HCL formatting, and diff whitespace checks passed.

Completion review found that CI did not execute the Python budget regression.
The existing infrastructure contract step now runs it; the local regression
passed again after this wiring change.

One verification pass stopped after the successful OCR apply because spend changed
during the observation interval. Its configuration remained correct, and provider
source omits spend from updates. Only the remaining voice plan was applied on
continuation; all seven final key plans then returned exit 0.

No inference or application E2E was run. Graphify's canonical AST update completed,
but its installed parser lacks Terraform/HCL support; source and actual plans are
the evidence for those formats.

## Continuing work and recovery

The [reconciliation manifest](receipts/2026-11-28-litellm-reconciliation/reconciliation.json)
identifies 16 tracked retirements and 11 deployments outside production state:
three duplicate desired aliases, six duplicate retired aliases, and two Apollo
supplemental aliases. Applying the production plan alone leaves 27 deployments
across 24 aliases. Removing every candidate would leave exactly the 16 declared
deployments. Delete by exact ID: three duplicates share aliases that must survive.

Five legacy keys still grant undeclared models: `memory-v2`,
`karakeep-20260713`, `openwebui-20260713`, `home-assistant-20260713`, and
`ha-localize`. Their consumer mappings need resolution before withdrawing those
routes. Grants are dependency indicators, not proof of recent traffic.
`scripts/apollo-dsx-route.py` can recreate one supplemental route; settle its
ownership before strict pruning. The automatic apply destroy guard remains intact.

Budget and permission rollback values are in the key update receipt. Refresh and
review a new production plan before any authorized deletion; the private encrypted
plans are temporary evidence. Model recreation may change IDs and requires the
owning configuration and credential references.

## Human seed and accepted steering

> litellm shows more models than the ones implemented on iac. Shouldnt they be deleted on apply from iac?

> check iac plan and lets see live models. Lets prepare reconcile

> lets update keys permissions and increase opencode, ocr and agens keys limits to 250

The final answer, **“Use $250/day for all three”**, superseded the earlier weekly
choice. The three named targets are OpenCode, OCR, and Hermes; DeepSeek harness
and other budgets were excluded.
