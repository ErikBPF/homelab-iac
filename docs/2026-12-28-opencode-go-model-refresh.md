# LiteLLM model refresh

The [Go model catalog](https://opencode.ai/zen/go/v1/models) lists
glm-5.4 for chat completions and jev-1.16 for System One decisions.
The GLM route accepts text, images and PDF documents. Its input window
and output limit remain 1000000 and 131072 tokens. JEV has a 64000-token
context and input cost of 0.021 USD per million. Keep its existing
adapter and verify decision compatibility separately before relying on it.

Retire deepseek-flash-local. Keep deepseek-v4.1-flash on OpenCode Go.
The OpenCode key loses the retired local model and replaces glm-5.3
with glm-5.4. There is no new JEV, Hermes or OCR grant. The Work
gateway has independent model IDs.

## Delivery and checks

The production plan should add exactly the two new aliases and remove
the two previous versions plus the retired local model. Review the
Discovery session-header configuration before switching clients. Roll
out the matching desktop configurations alongside the grant change.
An older client may still request a retired ID. Never silently substitute
a cloud endpoint for a local model.

Run the personal GLM and Codex subscription contracts, S05 and the
LiteLLM Bats tests. Verify model registration and exact grants after
any live changes. These checks do not establish inference compatibility.
For rollback restore the previous GLM and JEV aliases, client selections
and matching GLM grant. Keep the retired local backend absent.

## Existing keys

The personal key must already be imported into the dedicated encrypted
state. Reject creation or replacement. The legacy script refuses writes
to that key. Check the live grants independently because provider 1.2.4
can miss nested fields on imported keys. The one-time Terraform migration
guards the expected model delta. The Hermes assignment changes only team
ownership. Verify both identities and their unchanged budgets after apply.
