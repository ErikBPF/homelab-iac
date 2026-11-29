# Home Assistant speech repair

## Outcome and reason

Human seed: “tried multiple comands now and none worked”. The exact commands were
“liga a luz da mesa varanda; liga a luz da cozinha; liga a luz da mesa sala”.
The prior successful planner probes did not exercise microphone transcription
or speech playback. All three recorded attempts failed at STT, before producing
text: HA's Whisper integration used a deleted LiteLLM key and received HTTP401.

The STT credential has been replaced through HA's supported reconfiguration API,
retaining its endpoint, model and options. An actual recorded WAV now completes
HA's isolated STT stage. This proves the authentication repair, not recognition
accuracy: the captured commands still lose or distort words. Parakeet and a
room-name glossary were compared against the same recordings; neither restored
all commands reliably, so neither change was applied.

TTS has an independent failure: its old credential is invalid, and the configured
`tts-pt-br` alias and backend were retired. This change restores only that voice
route with a dedicated GitOps workload. Deployment and complete speech validation
remain pending at this draft revision.

## Changes and boundaries

`homelab-gitops` owns a small authenticated Thalita MP3 adapter, its namespace,
ingress, network policy and ESO projection. The existing wildcard Kubernetes
proxy supplies TLS; no new host activation is required. Runtime source and a
frozen dependency lock use a digest-pinned official Python/uv image through
Harbor. Input, response size, concurrency and synthesis duration are bounded.

This repository owns a separate random backend credential in
`secret/home-services/ha-tts`, its narrow writer policy, one `audio_speech` model
route and the HA inference key's additional model grant. The backend credential
is supplied through a sensitive map outside the public model catalog, preserving
stable `for_each` addresses. The new secret unit remains outside unattended drift
and apply while this operator-driven voice rollout is verified. Only offline `terragrunt render` uses a dummy output;
plan and apply must resolve real dependency state. No HA inference or actuation
credential is projected into the speech namespace.

Microsoft receives synthesis text, so the route is declared non-confidential.
The existing Thalita profile explicitly requests MP3 with no chime or audio
normalization. Orion activation remains deferred. Other retired aliases stay
absent, and existing key grants and limits remain unchanged.

## Evidence, delivery and recovery

Adapter tests first failed because the backend was absent, then passed through
its real HTTP handler with only the upstream speech client mocked. Independent
review found that a very large numeric speed returned HTTP500; an assertion-failing
regression now verifies HTTP400. The exact frozen runtime also exposed an invalid
uv CLI flag, which was removed before deployment. A nonroot, read-only container
then installed the frozen dependencies and imported the runtime successfully.

The saved HA-key plan updates its allowlist in place without changing the key.
The backend-secret plan creates one random credential and one KV entry.
The scoped writer-policy plan is additive; it also includes the already-declared
voice-secret paths missing from the live policy. No deletion is planned. Full
owner checks and final independent review are recorded with the delivery evidence.

Deploy the credential first, then the backend and ESO namespace grant, then the
gateway route and HA grant. Verify authenticated MP3 through LiteLLM before
refreshing HA's existing TTS parent. Finally run a non-actuating Assist speech
question end to end. Physical satellite capture/playback still requires an
observed human attempt. Recovery restores the previous HA selection before
removing a consumed route; existing unrelated host and HA configuration must be
preserved.

## Backend model identity follow-up

The restored route completed real HA speech. A post-inference plan then found
that LiteLLM1.110.2 enriched its zero character price with the paid OpenAI tts-1
rate. The provider serialized zero correctly, and the local speech hotpatch does
not change pricing. This can produce false proxy budget charges for the free
Edge backend.

Use the backend-supported tts-pt-br model identity instead of tts-1. The public
alias, endpoint, credential, voice and supported audio mode stay the same. This
removes the borrowed paid-model identity from fallback lookup. The strengthened
contract first failed against the old identity, then passed. Qualification must
include one real gateway speech call and a post-inference no-change plan on the
actual runtime; static source review alone cannot establish that result.
