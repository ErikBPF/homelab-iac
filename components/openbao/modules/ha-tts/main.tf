resource "random_password" "backend" {
  length  = 48
  special = false
}

resource "vault_kv_secret_v2" "backend" {
  mount = "secret"
  name  = "home-services/ha-tts"
  # The generated password already lives in encrypted state; detect every rotation.
  data_json = jsonencode({ TTS_API_KEY = random_password.backend.result })
}

output "backend_key" {
  value     = random_password.backend.result
  sensitive = true
}
