# HA private publisher: recover the first credential handoff

The approved harness release needs the previously declared private publisher. Its first provisioning created private Harbor project 9 and HA-only robot 20, then OpenBao rejected the expired publisher AppRole SecretID before the write-only credential handoff. The generated robot password cannot be recovered from state.

Set only `ha_harness_publisher_rotation_generation` to 2. The shared `rotation_generation` stays 1; existing fleet readers and Cognee credentials remain unchanged. Recovery rotates the newly created, unused HA publisher credential and creates `secret/home/ha-harness-harbor-publisher` with the matching write-only generation. Do not retry only the missing secret with a new ephemeral password: that would not update Harbor's stored credential.

The existing controller RoleID was verified against the encrypted operator store. Its expired SecretID was refreshed through the desktop owner's capture recipe in an isolated checkout; no existing SecretID was revoked. Only that encrypted field and Sops metadata changed. The bootstrap Python runtime needed the configured system CA bundle; failed preflights explicitly reported that no credential issuance occurred. The successful capture is a separate owner-source change.

The saved recovery plan contains one create and one update, with zero destroys: the exact HA secret and HA robot. The project remains private, the robot retains project-scoped repository pull/push and 365-day expiry, and no existing fleet resource appears in the change set. The OpenBao foundation policy plan is clean, so no policy apply is needed. These targeted plans do not establish that every unrelated infrastructure unit is clean.

Evidence is retained under `/tmp/ha-merge-deploy-20261129-h87_j74f/`: the initial three-create plan and failed apply are preserved as `generation1-*`; `fleet-summary.json` describes recovery without secret values. Sanitized independent review, encrypted plan hash, successful handoff and subsequent publisher/reader checks remain separate receipts. Temporary storage may expire.

User authorization is “merge and deploy. After that dry run phreases”. Apply the reviewed saved recovery plan after merging this input change. Require a clean targeted post-plan, actual private image publication with anonymous denial, and a managed-reader pull before updating the Servarr image pin. Recreate only Discovery's HA harness; no Orion activation or device actuation belongs to this recovery.

If the handoff fails again, preserve the project and robot, stop before publication, and inspect the exact authentication/write failure. Never advance the shared generation, revoke fleet credentials, or destroy the project to recover this deployment.
