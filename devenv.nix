{ pkgs, lib, config, inputs, ... }:

{
  # Load .env (per-environment UniFi API keys) into the shell.
  dotenv.enable = true;

  # Terraform/OpenTofu environment variables
  env.TF_DATA_DIR = ".terraform";

  # Pin Terragrunt to OpenTofu. A system `terraform` binary exists and would
  # otherwise be picked up — but it cannot read OpenTofu-encrypted state.
  env.TG_TF_PATH = "${pkgs.opentofu}/bin/tofu";

  # Shared provider plugin cache — one download instead of one per unit
  # (OpenTofu 1.12 made the shared cache lockfile-safe).
  env.TF_PLUGIN_CACHE_DIR = "${config.devenv.root}/.terraform.d/plugin-cache";

  # https://devenv.sh/packages/
  packages = [
    pkgs.git
    pkgs.opentofu
    pkgs.terragrunt
    pkgs.jq
    pkgs.just
    pkgs.curl
    pkgs.sops
    pkgs.age
    pkgs.secretspec
    pkgs.bats
    pkgs.shellcheck
    pkgs.go
  ];

  enterShell = ''
    mkdir -p "$TF_PLUGIN_CACHE_DIR"
    # Decrypt the sops-managed secrets into the dotenv-loaded .env if missing.
    if [ -f .env.sops ] && { [ ! -f .env ] || [ .env.sops -nt .env ]; }; then
      tmp=.env.tmp.$$
      if sops -d --input-type dotenv --output-type dotenv .env.sops > "$tmp"; then
        chmod 600 "$tmp"
        mv "$tmp" .env
      else
        rm -f "$tmp"
        echo 'homelab-iac: .env refresh failed; keeping the existing copy' >&2
      fi
    fi
    # Terragrunt dependency output reads bypass per-unit inputs.
    # Expand only inside the shell; never evaluate the passphrase into Nix.
    export TF_VAR_state_passphrase="''${UNIFI_STATE_PASSPHRASE:-}"
    # State backend is MinIO (S3). OpenTofu's s3 backend reads AWS_*; our creds
    # live as MINIO_TFSTATE_* in .env. Map them so plan/apply reach the bucket.
    export AWS_ACCESS_KEY_ID="''${MINIO_TFSTATE_ROOT_USER:-}"
    export AWS_SECRET_ACCESS_KEY="''${MINIO_TFSTATE_ROOT_PASSWORD:-}"
    # One canonical home for runtime provider tokens: OpenBao secret/iac/github
    # and secret/iac/dockerhub, resolved through SecretSpec with this repo's
    # AppRole. Nothing is read from .env.sops for them. If OpenBao is
    # unreachable the variables stay unset so the shell still works for
    # break-glass recovery.
    if [ -n "''${VAULT_ROLE_ID:-}" ] && [ -n "''${VAULT_SECRET_ID:-}" ]; then
      if GITHUB_TOKEN="$(secretspec get GITHUB_TOKEN --file secretspec.toml --profile iac --reason "iac devshell")"; then
        export GITHUB_TOKEN
      else
        echo "homelab-iac: GITHUB_TOKEN unavailable from OpenBao; GitHub component applies will fail (break-glass only)" >&2
      fi
      if DOCKERHUB_TOKEN="$(secretspec get DOCKERHUB_TOKEN --file secretspec.toml --profile iac --reason "iac devshell")"; then
        export DOCKERHUB_TOKEN
      else
        echo "homelab-iac: DOCKERHUB_TOKEN unavailable from OpenBao; github/repos rejects the missing input before planning" >&2
      fi
    fi
    echo "homelab-iac devenv"
    tofu version | head -1
    terragrunt --version | head -1
  '';

  # Pre-commit hygiene. Fast formatters on commit; tflint catches syntax /
  # provider-rule issues. https://devenv.sh/git-hooks/
  git-hooks.hooks = {
    tofu-fmt = {
      enable         = true;
      name           = "tofu fmt";
      entry          = "${pkgs.opentofu}/bin/tofu fmt -check";
      files          = "\\.(tf|tfvars)$";
    };
    terragrunt-hclfmt = {
      enable         = true;
      name           = "terragrunt hcl format";
      entry          = "${pkgs.terragrunt}/bin/terragrunt hcl format --check --diff";
      files          = "\\.hcl$";
      pass_filenames = false;
    };
    tflint = {
      enable         = true;
      name           = "tflint";
      entry          = ''bash -euo pipefail -c 'dirname -z -- "$@" | sort -zu | xargs -0 -r -n1 ${pkgs.tflint}/bin/tflint --chdir' --'';
      files          = "\\.tf$";
    };
  };

  # See full reference at https://devenv.sh/reference/options/
}
