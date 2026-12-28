#!/usr/bin/env bats

@test "household HA routes use the local 4B tool route and the Orion router" {
  jq -e '
    (.models["ha-agent-qwen4b"].mode == "chat") and
    (.models["ha-agent-qwen4b"].model_api_base == "http://100.72.85.73:8088/v1") and
    (.models["deepseek-flash-local"].mode == "chat") and
    (.models["deepseek-flash-local"].model_api_base == "http://100.77.14.27:11542/v1") and
    (.models["ha-pqnld"].mode == "chat") and
    (.models["ha-pqnld"].model_api_base == "http://100.72.85.73:11560/v1") and
    (.models["parakeet-tdt-v3"].model_api_base == "http://100.72.85.73:9001/v1") and
    (.models["whisper-pt-br"].model_api_base == "http://100.72.85.73:9000/v1") and
    (.models | has("qwen-pqnld") == false and has("qwen3.8-flash-next") == false)
  ' components/litellm/environments/home/production/models.json
  test -f components/litellm/environments/home/ha-harness-key/terragrunt.hcl
  test -f components/openbao/environments/home/ha-harness-litellm/terragrunt.hcl
}

@test "Apollo serves tools and typed classification through the same Qwen4" {
  jq -e '
    .models as $m |
    ($m["qwen4-basalt"].model_api_base == "http://100.77.14.27:18643/v1") and
    ($m["qwen4-basalt"].supports_tools == true) and
    ($m["qwen4-basalt-pqnld"].model_api_base == "http://100.77.14.27:18643/pqnld/v1") and
    ([$m["qwen4-basalt"], $m["qwen4-basalt-pqnld"]] | all(.base_model == "qwen4" and .context_limit == 253952 and .output_limit == 8192))
  ' components/litellm/environments/home/production/models.json
}
