# Romozina on Apollo

The dedicated team and key permit one concurrent request to qwen4-basalt.
Keep the existing shared Hermes grants unchanged.

Wait until all related changes land on main before applying or activating
any part of this rollout. Follow the [writer policy runbook](openbao-foundation.md)
with fresh plans. Verify the intended new grants and removal of the retired
harness grants. Then use the ordinary AppRole for the romozina-key and
romozina-litellm units, in that order. Stop on unrelated changes.

Verify the primary agent can render the handoff and reach the local model.
Check that a cloud route is denied before switching traffic. Restore the
previous Discovery configuration before revoking the new key on rollback.
