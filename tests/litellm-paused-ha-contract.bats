#!/usr/bin/env bats

@test "household HA routes use the local 4B tool route and both pqnld aliases" {
  jq -e '
    (.models["ha-agent-qwen4b"].mode == "chat") and
    (.models["ha-agent-qwen4b"].model_api_base == "http://100.90.113.117:8088/v1") and
    (.models["deepseek-flash-local"].mode == "chat") and
    (.models["deepseek-flash-local"].model_api_base == "http://100.77.14.27:11542/v1") and
    (.models["ha-pqnld"].mode == "chat") and
    (.models["ha-pqnld"].model_api_base == "http://kepler:11560/v1") and
    (.models["qwen-pqnld"].mode == "chat") and
    (.models["qwen-pqnld"].model_api_base == "http://100.72.85.73:11560/v1")
  ' components/litellm/environments/home/production/models.json
  test -f components/litellm/environments/home/ha-harness-key/terragrunt.hcl
  test -f components/openbao/environments/home/ha-harness-litellm/terragrunt.hcl
}
