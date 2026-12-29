# Import the existing workstation key. Its credential remains with the client.
resource "litellm_key" "opencode" {
  key_alias       = "opencode-20260713"
  models          = jsondecode(file("${path.module}/models.json"))
  max_budget      = 250
  budget_duration = "1d"

  lifecycle {
    prevent_destroy = true
    # Provider 1.2.4 sends empty unrelated fields on import-based updates.
    ignore_changes = all
  }
}

resource "terraform_data" "grants" {
  triggers_replace = jsondecode(file("${path.module}/models.json"))

  provisioner "local-exec" {
    command = "python3 grants.py"
    environment = {
      TARGET_ID = sensitive(litellm_key.opencode.id)
      MODELS    = jsonencode(self.triggers_replace)
    }
  }
}
