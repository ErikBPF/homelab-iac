# LiteLLM legacy models and keys retired

**Status:** Applied and verified against merged source `66c1045`. The production
catalog now contains exactly the 16 model IDs declared by IaC. Twenty-seven
legacy or duplicate deployments and five selected consumer keys were removed.

## Outcome and authorization

The original catalog audit found 43 deployments across 34 aliases. Sixteen
deployments were desired, sixteen legacy deployments remained in Terraform
state, and eleven additional rows existed outside production state. Three of
those extra rows shared desired aliases, so name-based deletion would have risked
the embedding, reranking, and transcription routes that must survive.

The human instruction was preserved verbatim:

> lets remove legacy

The explicit scope answer was:

> Remove models and retire the five legacy keys

That selection authorized retiring `memory-v2`, `karakeep-20260713`,
`openwebui-20260713`, `home-assistant-20260713`, and `ha-localize`. These five
credentials stop authenticating. Eighteen other key identities remain; their
budgets, grants, and limits were checked during the remaining model cleanup.
OpenCode, OCR, and Hermes retain their $250 daily limits.

## Changes and observed evidence

Fresh inventory matched every ID in the reviewed retirement manifest. No retained
bounded key granted a retiring alias. The production saved plan contained exactly
16 model deletions and 16 unchanged resources, with no additions or updates.

After the five key retirements, the reviewed encrypted plan removed the sixteen
tracked deployments. Eleven exact-ID API deletions removed the other rows:
six duplicates of retired aliases, three duplicates of desired aliases, and the
two supplemental Apollo aliases. Every desired ID survived. Final inventory
contains sixteen deployments and sixteen aliases; the production owner plan
returned exit 0.

The obsolete Apollo creation scripts and their tests were removed, together with
the CI invocation of their retired test. The experiment documents are marked
historical. Current Apollo DeepSeek access remains declared as
`deepseek-flash-local`; this work does not alter serving workloads.

Sanitized evidence:

- [Preflight and exact batches](receipts/2026-11-28-litellm-legacy-retirement/preview.json)
- [Reviewed resource actions](receipts/2026-11-28-litellm-legacy-retirement/plan-summary.json)
- [Deletion and final-plan receipt](receipts/2026-11-28-litellm-legacy-retirement/retirement-receipt.json)
- [Surviving model IDs](receipts/2026-11-28-litellm-legacy-retirement/final-models.json)

## Limits and recovery

The first registry check expired after eight seconds while the catalog still
propagated the tracked deletions. Both model-info endpoints subsequently showed
the expected 27 rows. No tracked deletion was retried; the final exact-ID check
converged after the remaining batch.

The legacy model configuration backup was encrypted to the repository's existing
age recipient and decrypted successfully for round-trip verification. The private
backup, raw provider output, and credentials are excluded from Git. Initial backup
encryption failed on configuration selection; a temporary, purpose-specific SOPS
configuration succeeded before any live mutation.

Model restoration requires an explicit decision and may create new deployment
IDs. Restoring a retired consumer requires provisioning and delivering a key
through its owning secret workflow. Deleting a proxy model does not delete model
weights or serving data. Inference E2E was not run; the observed acceptance is
exact catalog membership, retained identities, and a clean production plan.
