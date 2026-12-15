variable "history_backup_recipient" {
  description = "One verified ASCII-armored OpenPGP public key for history backup encryption."
  type        = string
  validation {
    condition = (
      startswith(trimspace(var.history_backup_recipient), "-----BEGIN PGP PUBLIC KEY BLOCK-----") &&
      endswith(trimspace(var.history_backup_recipient), "-----END PGP PUBLIC KEY BLOCK-----") &&
      length(regexall("-----BEGIN ", var.history_backup_recipient)) == 1
    )
    error_message = "Provide one armored OpenPGP public recipient."
  }
}

resource "random_password" "database" {
  for_each = toset(["POSTGRES_PASSWORD", "BACKUP_PASSWORD"])
  length   = 48
  special  = false
}

resource "tls_private_key" "server" {
  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_self_signed_cert" "server" {
  private_key_pem       = tls_private_key.server.private_key_pem
  dns_names             = ["postgres.ha-history.svc"]
  validity_period_hours = 8760
  allowed_uses          = ["digital_signature", "server_auth"]
}

locals {
  history = merge(
    { for name, password in random_password.database : name => password.result },
    {
      SERVER_CERT      = tls_self_signed_cert.server.cert_pem
      SERVER_KEY       = tls_private_key.server.private_key_pem
      CA_CERT          = tls_self_signed_cert.server.cert_pem
      BACKUP_RECIPIENT = trimspace(var.history_backup_recipient)
    }
  )
}

# vault_kv_secret_v2 in 5.10.1 drops a zero CAS. Send the KV v2 envelope verbatim.
resource "vault_generic_endpoint" "history" {
  path           = "secret/data/home-services/ha-history"
  disable_delete = true
  disable_read   = true
  data_json = jsonencode({
    options = { cas = 0 }
    data    = local.history
  })

  lifecycle {
    prevent_destroy = true
  }
}

data "vault_kv_secret_v2" "history" {
  mount      = "secret"
  name       = "home-services/ha-history"
  depends_on = [vault_generic_endpoint.history]

  lifecycle {
    postcondition {
      condition     = nonsensitive(self.data == tomap(local.history))
      error_message = "Unexpected history secret revision. Review the live version before rotation."
    }
  }
}

output "history_path" {
  description = "Verified runtime path for the ExternalSecret."
  value       = data.vault_kv_secret_v2.history.path
}
