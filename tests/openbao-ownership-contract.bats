#!/usr/bin/env bats

@test "S08 imports the existing OpenBao runtime-secret foundation" {
  module=components/openbao/modules/runtime-secret-foundation/main.tf
  grep -q 'resource "vault_mount" "secret"' "$module"
  grep -q 'resource "vault_auth_backend" "approle"' "$module"
  grep -q 'resource "vault_policy" "home_read"' "$module"
  grep -q 'resource "vault_policy" "iac_writer"' "$module"
  grep -q 'resource "vault_policy" "eso"' "$module"
  grep -q 'resource "vault_approle_auth_backend_role" "vault_agent"' "$module"
  grep -q 'resource "vault_approle_auth_backend_role" "iac_writer"' "$module"
  grep -q 'resource "vault_approle_auth_backend_role" "eso"' "$module"
  ! grep -R -q '^import {' components/openbao
}

@test "S08 preserves the ESO read-only policy and TTL" {
  module=components/openbao/modules/runtime-secret-foundation/main.tf

  grep -Fq 'path "secret/data/lab/*"' "$module"
  grep -Fq 'path "secret/metadata/lab/*"' "$module"
  grep -Fq 'path "secret/data/shared/*"' "$module"
  grep -Fq 'token_policies = ["eso"]' "$module"
  grep -Fq 'token_ttl      = 1200' "$module"
  grep -Fq 'token_max_ttl  = 3600' "$module"
}

@test "S08 root-bootstrap unit is excluded from unattended AppRole drift" {
  run grep -Fx components/openbao/environments/home/runtime-secret-foundation tests/fixtures/drift-monitored-units.txt
  [ "$status" -eq 1 ]
}

@test "S08 preserves every live Vault Agent policy and TTL" {
  module=components/openbao/modules/runtime-secret-foundation/main.tf

  grep -Fq 'token_policies = ["discord-read", "home-read", "kindle-release-read", "github-app-management"]' "$module"
  grep -Fq 'token_ttl      = 3600' "$module"
  grep -Fq 'token_max_ttl  = 14400' "$module"
}

@test "S08 bootstrap can use an ephemeral root token without storing it" {
  grep -q 'variable "vault_addr"' components/openbao/root.hcl
  grep -q 'variable "vault_token"' components/openbao/root.hcl
  grep -Fq 'address          = var.vault_addr' components/openbao/root.hcl
  grep -q 'dynamic "auth_login"' components/openbao/root.hcl
  grep -Fq 'vault_addr      = get_env("VAULT_ADDR", "https://openbao.homelab.pastelariadev.com")' components/openbao/root.hcl
  grep -Fq 'vault_token     = get_env("VAULT_TOKEN", "")' components/openbao/root.hcl
}

@test "history bootstrap accepts a public recipient and stays outside unattended access" {
  writer=components/openbao/modules/runtime-secret-foundation/main.tf
  module=components/openbao/modules/ha-history/main.tf
  run grep -Fq 'ha-history' "$writer"
  [ "$status" -eq 1 ]
  grep -Fq 'secret/data/home-services/ha-history' "$module"
  run grep -Fq 'recovery/ha-history' "$module"
  [ "$status" -eq 1 ]
  grep -Fq 'BEGIN PGP PUBLIC KEY BLOCK' "$module"
  grep -Fq 'postgres.ha-history.svc' "$module"
  grep -Fq 'options = { cas = 0 }' "$module"
  run grep -Fxq components/openbao/environments/home/ha-history tests/fixtures/drift-monitored-units.txt
  [ "$status" -eq 1 ]
}
