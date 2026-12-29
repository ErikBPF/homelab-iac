resource "litellm_team" "consumer" {
  team_alias = "hermes"
  models     = ["deepseek-v4.1-flash", "codex-gpt-6.3-astra"]
}

# Importing a script-owned key with provider 1.2.4 loses nested metadata.
resource "terraform_data" "assignment" {
  triggers_replace = litellm_team.consumer.id

  provisioner "local-exec" {
    command = "python3 assign.py"
    environment = {
      TEAM_ID = self.triggers_replace
      MODELS  = jsonencode(litellm_team.consumer.models)
    }
  }
}
