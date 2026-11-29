# LiteLLM keys updated and model reconciliation prepared

**Status:** Legacy cleanup completed in the
[retirement record](2026-11-28-litellm-legacy-retirement.md). The receipts below
preserve preparation and key updates before that authorized cleanup.

The three subscription keys now have $250 daily budgets, and twelve known keys
match their inspected model permissions. All seven Terraform key units returned
zero-change plans on the inspected revision. The initial catalog contained 43
deployments across 34 aliases against 16 declared models; retirement subsequently
converged it to those 16 declared IDs.

## Outcome and scope

Inspected revision: `13c6e37e07df975cfa8bdb70ba06bf807001eef4`, branch
`ops/litellm-reconcile-20261128`. Unrelated checkout edits were preserved.
Credentials, key fingerprints, raw state, and raw plan JSON are excluded from receipts.

The PR preserves HA Flash Next access from subsequent main commit `6daca2d`;
its [apply and handoff remain pending](2026-11-28-ha-flash-next-key.md).
Clean-plan receipts bind to `13c6e37`, not that later grant. Rebased regressions passed.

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

The [required review](https://github.com/ErikBPF/homelab-iac/pull/215#issuecomment-7248415919)
identified a concurrent revocation race in budget-only writes. An assertion-failing
reproduction confirmed it. Writes now contain only differing fields; the regression
verifies that a concurrent model revocation survives and readback reports the
conflict. [Repair evidence](receipts/2026-11-28-litellm-reconciliation/review-fix.json)
records the finding and its disposition.

Verification paused after OCR's successful apply because spend changed. Settings
matched; provider payloads omit spend. Only the remaining voice plan was applied
next, then all seven final key plans returned exit 0.

No inference or application E2E was run. Graphify's canonical AST update completed,
but its installed parser lacks Terraform/HCL support; source and actual plans are
the evidence for those formats.

## Historical retirement plan and recovery

The [reconciliation manifest](receipts/2026-11-28-litellm-reconciliation/reconciliation.json)
identifies 16 tracked retirements and 11 deployments outside production state:
three duplicate desired aliases, six duplicate retired aliases, and two Apollo
supplemental aliases. Applying the production plan alone leaves 27 deployments
across 24 aliases. Removing every candidate would leave exactly the 16 declared
deployments. Delete by exact ID: three duplicates share aliases that must survive.

Five legacy keys granted undeclared models: `memory-v2`,
`karakeep-20260713`, `openwebui-20260713`, `home-assistant-20260713`, and
`ha-localize`. The user subsequently chose to retire all five keys along with
the legacy models. The two Apollo creation helpers were removed to prevent
recreation. The automatic apply destroy guard remains intact.

Rollback values are in the key update receipt. Any authorized deletion requires
a fresh reviewed production plan. Private encrypted plans are temporary evidence;
model recreation may change IDs and requires owning configuration and credential references.

## Human seed and accepted steering

> litellm shows more models than the ones implemented on iac. Shouldnt they be deleted on apply from iac?

> check iac plan and lets see live models. Lets prepare reconcile

> lets update keys permissions and increase opencode, ocr and agens keys limits to 250

The final answer, **“Use $250/day for all three”**, superseded the earlier weekly
choice. The three named targets are OpenCode, OCR, and Hermes; DeepSeek harness
and other budgets were excluded.
