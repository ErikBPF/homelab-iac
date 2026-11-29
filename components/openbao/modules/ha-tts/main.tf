resource "random_password" "backend" {
  length  = 48
  special = false
}

resource "vault_kv_secret_v2" "backend" {
  mount                = "secret"
  name                 = "home-services/ha-tts"
  data_json_wo         = jsonencode({ TTS_API_KEY = random_password.backend.result })
  data_json_wo_version = 1
}

output "backend_key" {
  value     = random_password.backend.result
  sensitive = true
}
