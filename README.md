# homelab-iac

> **SSOT role:** owns **Terraform-managed infrastructure and external/platform
> control planes** — network and edge resources, GitHub settings, and LiteLLM
> API resources. Workload lifecycle stays with its workload repo; secret values
> stay in Vault.
> `fleet.json` is a deliberate vendored snapshot of desktop-nixos's canonical
> file. Refresh and review it when the canonical fleet changes, then commit the
> snapshot here. Terraform reads only this repo's pinned copy, never a sibling
> working tree.

Declarative, git-versioned **homelab infrastructure-as-code** (OpenTofu +
Terragrunt). Components, each under its own top-level dir:

- **`unifi/`** — the UniFi network layer (`ErikBPF/unifi`, a signed fork): networks/VLANs,
  WLANs, DNS, DHCP reservations. The substrate the fleet sits on.
  Environment: `home` (UDM Pro/SE at `https://192.168.10.1`).
- **`tailscale/`** — the Tailscale tailnet (`tailscale/tailscale`): ACL policy
  file + DNS (nameservers, MagicDNS, search paths). The overlay-network layer.
- **`cloudflare/`** — the public edge (`cloudflare/cloudflare`): DNS records for
  `pastelariadev.com` (tunnel CNAMEs). The public-DNS layer.
- **`github/`** — repo settings + Actions/workflow-token permissions
  (`integrations/github`) for all active `ErikBPF` repositories. Codifies the toggles whose
  drift broke the auto-update lanes. See `docs/2026-07-08-github-repo-iac.md`.
- **`components/litellm/`** — LiteLLM models, aliases, routing, access, and
  budgets through the Terraform provider. The runtime container stays in
  `servarr`; provider secret values stay in Vault.

Project scaffolding follows the `datafoundation-iac` devenv/Terragrunt pattern.

## Active implementation plan

- [`docs/2026-11-22-argus-grafana-reader.md`](docs/2026-11-22-argus-grafana-reader.md) — manual Grafana Viewer identity bootstrap and bounded Vault token handoff; live approval pending.

- [`docs/2026-09-07-paused-ha-route.md`](docs/2026-09-07-paused-ha-route.md) — pause record for the household HA route, superseded when the 4B route resumed on Kepler's Vulkan stack.
- [`docs/2026-10-13-discovery-route-approval.md`](docs/2026-10-13-discovery-route-approval.md) — restore Discovery's exact advertised host routes without broadening DNS or ACL policy.
- [`docs/2026-10-13-tailnet-dns-hardening.md`](docs/2026-10-13-tailnet-dns-hardening.md) — adopt split DNS, guard Discovery identity, retain roaming checks and refresh the published drift-checker pin.
- [`docs/2026-07-12-infrastructure-ssot-implementation-plan.md`](docs/2026-07-12-infrastructure-ssot-implementation-plan.md) — fleet-wide infrastructure-resource SSOT, LiteLLM Terraform control plane, runtime-secret cutover, DR, and bounded chaos engineering.
- [`docs/2026-07-12-litellm-provider-strategy.md`](docs/2026-07-12-litellm-provider-strategy.md) — provider importer, metadata parity, least-privilege authentication, and temporary-fork exit criteria.
- [`docs/behaviors/infra-ssot-hard-cutover/`](docs/behaviors/infra-ssot-hard-cutover/) — human behavior seed and TDD contract.

## Where this fits — the homelab fleet

This repo is the declarative infrastructure and control-plane layer.
[`desktop-nixos`](https://github.com/ErikBPF/desktop-nixos) remains the source
of truth for hosts; workload repositories remain responsible for runtime
lifecycle and application behavior.

| Sister repo | Owns | Coupling to this repo |
|---|---|---|
| `desktop-nixos` | Fleet host OS (kepler, orion, discovery, pathfinder, endeavour…) | **Addressing contract** — the fixed-IP reservations here assign the IPs those hosts use (e.g. `kepler` → `.230`, `homeassistant` → `.115`, `archinaut` → `.225`, `nix-erik` → `.125`). Change a host's IP in one repo, update the reservation in the other. |
| `servarr` | Container stacks on kepler/discovery/orion | Containers talk over the LAN/VLANs defined here; ingress resolves via the static DNS records. |
| `hermes-flake` | hermes-agent on kepler | Runs on a host addressed by a reservation here. |
| `home-assistant-config` | HA app config | HA host = the `homeassistant` reservation (`.115`); voice backend on kepler. |
| `klipper-biqu` (→ `archinaut`) | 3D-printer host config | Printer host = the `archinaut` reservation (`.225`). |

Rule of thumb: when a host IP or a service hostname changes, the matching half
is a **reservation** or **DNS record** in this repo. Keep them in sync.

## Coverage & gaps

**Managed in code** (zero-diff import): _UniFi_ — networks (`Default`, `Main`),
WLANs (×3), static DNS (×2), DHCP reservations (×22); _Tailscale_ — ACL policy
file (`tailscale/acl/policy.hujson`) + DNS (nameservers, MagicDNS, search paths);
_Cloudflare_ — public DNS for `pastelariadev.com` (3 tunnel CNAMEs) + the
`homeassistant-remote-access` tunnel ingress (ha, rpg);
_AdGuard_ — provider-supported singleton config, DNS rewrites, `user_rules`,
blocklist filters.

This gives DNS-as-code at every layer: **public** (Cloudflare) · **LAN** (UniFi
static DNS) · **tailnet** (Tailscale MagicDNS) · **filtering** (AdGuard).

> **AdGuard ownership split:** Terraform owns every field supported by the
> pinned `ErikBPF/adguardhome` provider, including the singleton base config,
> rewrites, user rules, and filters. Credentials, users, TLS key/certificate
> material, DHCP, runtime data, and provider-unsupported bootstrap fields remain
> Servarr/Vault/SOPS-owned. `AdGuardHome.yaml` remains runtime persistence, not
> the authority for provider-supported fields.

**Not manageable with the `ErikBPF/unifi` fork — stays UI-managed:**

- **OpenVPN-client network `OpenVPN USA`** (NordVPN). The `network` resource
  supports only `purpose = corporate|guest|wan|vlan-only` — there is no
  `vpn-client` purpose and no OpenVPN-client resource. The provider exposes only
  `setting_teleport` (WireGuard) and `setting_magic_site_to_site_vpn` (IPsec
  S2S), neither of which is an outbound OpenVPN client. Also holds NordVPN
  credentials. (Its policy route is currently **disabled** anyway.)
- **Traffic routes / policy-based routing** — no `traffic_route` resource.
- **WLAN groups** — no resource (WLANs bind to AP groups, which we do set).
- **MikroTik switches** (`192.168.10.2` `Mikrotik servidor`, `.3` `Mikrotik Sala`)
  run **swOS** — web-UI only, no API/SSH/REST, so no Terraform provider applies
  (`terraform-provider-routeros` needs RouterOS). They are captured here only as
  DHCP reservations. (RouterOS migration would be required to manage them as code,
  and only CRS-series hardware can run it.)

**At defaults — not worth importing** (would add noise, no real config): the
predefined `user_group` (Default), `radius_profile` (Default), firewall zones,
and the global `setting_*` (mgmt, ntp, country, …) are all stock. Import a
`setting_*` module only once you actually customize that setting.

**Empty — nothing to import:** static routes, port profiles, firewall
rules/groups, port-forwards, dynamic DNS, RADIUS accounts.

> **Drift detection is blind to the unmanaged surfaces above.** The scheduled
> drift check (`bin/drift-check.sh`, run on discovery) only plans the *managed*
> resources, so "no drift" means managed code matches reality — it says nothing
> about the OpenVPN client, traffic routes, WLAN groups, or the swOS switches.
> Changes there must be tracked by hand.

## State backend & recovery

State lives in a **MinIO bucket on discovery** (S3 backend, shared `backend.hcl`),
OpenTofu-encrypted on top, mirrored off-host to orion + kepler (Syncthing,
versioned) and snapshotted by restic. If MinIO or discovery is lost, follow
[`docs/disaster-recovery.md`](docs/disaster-recovery.md) — and note the **sops
age key is the single point of total loss** (everything else is committed but
age-encrypted).

## Layout

```
.
├── devenv.nix / devenv.yaml / .envrc   # devenv: opentofu, terragrunt, tflint, jq
├── .env.example                        # secrets template (copy -> .env, gitignored)
├── unifi/
│   ├── root.hcl                        # root: generates provider + encryption + backend
│   ├── default_flags.hcl               # allow_insecure (self-signed UDM cert)
│   ├── environments/<env>/
│   │   ├── env.hcl                      # env name, api_url, site
│   │   └── <stack>/terragrunt.hcl       # one live unit per stack
│   └── modules/<stack>/                 # network, wlan, dns, reservations, …
├── tailscale/
│   ├── root.hcl                        # root: tailscale provider + encryption + backend
│   ├── acl/  (terragrunt.hcl + policy.hujson)   # tailnet policy file
│   ├── dns/  (terragrunt.hcl)                    # nameservers, MagicDNS, search paths
│   └── modules/{acl,dns}/
└── cloudflare/
    ├── root.hcl                        # root: cloudflare provider (token-var) + encryption + backend
    ├── dns/  (terragrunt.hcl)                    # public DNS records (tunnel CNAMEs)
    ├── tunnel/  (terragrunt.hcl)                  # homelab tunnel ingress rules
    └── modules/{dns,tunnel}/
```

## Setup

1. `cp .env.example .env` and fill `UNIFI_API_KEY_home` (UniFi → Settings →
   Control Plane → Integrations → Create API Key; Network app ≥ 9.0.108).
2. `direnv allow` (or `devenv shell`) — loads the toolchain + `.env`.

## Apply rule (important)

**Never apply over Wi-Fi.** Network/VLAN/firewall changes can drop the
connection mid-apply and lock you out. Run `plan`/`apply` from a **wired** host
on the controller's LAN.

The merged-main runner (`bin/iac-apply.sh`) applies saved plans only after its
guards pass. Resource changes need exactly one complete, recognized OpenTofu
plan summary bound to that unit's planning invocation. Output-only changes use
the native OpenTofu 1.12.1 format: one unindented `Changes to Outputs:` header,
an output diff, and its complete two-line no-infrastructure footer, with no
resource actions or headings. Indented output values, including unchanged
heredoc text, are excluded from resource evidence only within that exact
unit-bound output section. Plain, data-source and multiline outputs are
covered by native fixtures. This checks human-readable plan evidence; it does
not structurally inspect saved-plan JSON or authenticate provider output.
Missing, ambiguous or unsupported evidence and parser failures stop before any
apply; destroy/replacement actions cannot be overridden by a zero-destroy
summary. Output-only changes still respect the human-only unit denylist.
Observed deletions in a native drift note do not count as planned destruction;
that exception requires one exact, ordered, unit-bound note/action boundary.
Incomplete or ambiguous drift sections stop before apply.
Inspect the saved revision and correct the evidence/parser before
retrying. Do not relax the guards to recover from a changed log format.

`cloudflare/certmanager-token` remains in the monitored scope, but a changed plan
refuses the entire apply pass unless
`IAC_APPLY_CERTMANAGER_LIFECYCLE_READY=1` is explicitly supplied. Unset, empty or
any other value refuses. A clean token plan does not block unrelated changes.
This gate is independent of `IAC_APPLY_DENYLIST`, and the attestation cannot
bypass destruction, replacement, evidence or denylist checks. It is checked again
on each convergence pass, before any saved plan in that pass is applied.

The variable is an operator attestation, not automatic proof. Before supplying
it, record the accepted Q10 prerequisites: provider capability, state adoption
with a clean token plan, value-safe consumer handoff, fresh certificate issuance
and served-certificate verification, and closure of the recorded predecessor
token by immutable ID. Preserve the last valid TLS Secret. The separate all-unit
clean-plan gate still includes Access policy reconciliation and its required
operator approval. No readiness value is enabled by this repository.

Desktop owns the caller and may supply the attestation through the existing
`homelab-iac-main-apply` service environment after that proof is reviewed.
Its caller records a refused revision in `refused-sha`; changing the environment
alone does not retry that revision. A new reviewed IaC revision or a separately
authorized operator retry is required. Removing the attestation closes future
admission without removing monitoring. Do not revert the guard to recover from
missing lifecycle evidence, and do not infer live rollout from a source merge.

## Workflow

```
cd unifi/environments/home/network
terragrunt plan
terragrunt apply
```

Whole environment: `cd unifi/environments/home && terragrunt run --all plan`.

## Importing a newly managed resource

Goal: reflect the *existing* live config into code and reach a clean plan
(no diff). Nothing is changed.

Per stack:

```
cd unifi/environments/home/<stack>
# discover ids (e.g. via the provider data sources or the controller API), then:
terragrunt plan -generate-config-out=generated.tf   # scaffold resource bodies
# transcribe values into the module inputs, import each resource into state:
terragrunt import 'unifi_<resource>.this["<key>"]' <id>
terragrunt plan                                      # must show: no changes
```

Use the existing modules as examples. Check state and the saved plan first;
do not repeat imports for resources already managed.

## Notes

- The `ErikBPF/unifi` fork drives the controller's **internal** API and can
  drift across Network-app upgrades — the pin lives in each
  `unifi/modules/*/versions.tf` and its lock files; re-`plan` after each
  controller update before trusting `apply`.
- UniFi uses the shared **S3 backend** from `backend.hcl`, with OpenTofu
  AES-GCM + PBKDF2 encryption configured in `unifi/root.hcl`. Follow
  [disaster recovery](docs/disaster-recovery.md) for key custody and recovery;
  do not treat the historical `unifi/.state/` directory as current state.
- Local `.env` inputs are disk-resident secrets and must remain gitignored.
  Keep secret values out of command output and version control.
- **Pre-commit** (devenv `git-hooks`): `tofu fmt`, `terragrunt hcl format`, and
  `tflint` run on commit. Active after `direnv allow` / `devenv shell`.

- [Voice routing rollout](docs/behaviors/voice-litellm/one-pager.md) — dedicated local aliases, scoped key and OpenBao handoff.
