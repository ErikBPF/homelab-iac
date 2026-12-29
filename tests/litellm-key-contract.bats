#!/usr/bin/env bats

@test "HA Thalita route uses an authenticated purpose backend" {
  jq -e '.models["tts-pt-br"] | .mode == "audio_speech" and .base_model == "tts-pt-br" and .input_cost_per_character == 0.000016 and .model_api_base == "https://ha-tts.k8s.pastelariadev.com/v1" and .privacy_tier == "non-confidential" and .default_voice == "pt-BR-ThalitaMultilingualNeural"' components/litellm/environments/home/production/models.json
  grep -Fq '"tts-pt-br"' components/litellm/environments/home/ha-harness-key/terragrunt.hcl
  grep -Fq 'lookup(var.model_api_keys, each.key, each.value.model_api_key)' components/litellm/modules/model/main.tf
  grep -Fq 'variable "model_api_keys"' components/litellm/modules/model/variables.tf
  grep -Fq '"tts-pt-br" = dependency.ha_tts.outputs.backend_key' components/litellm/environments/home/production/terragrunt.hcl
  grep -Fq 'TTS_API_KEY = random_password.backend.result' components/openbao/modules/ha-tts/main.tf
}

@test "LiteLLM provider mints the HA harness key" {
  ! grep -q 'key *= *var\.key' components/litellm/modules/key/main.tf
  ! grep -q 'variable "key"' components/litellm/modules/key/variables.tf
  grep -q 'resource "litellm_key" "rotation"' components/litellm/modules/key/main.tf
  ! grep -q 'resource "litellm_key" "this"' components/litellm/modules/key/main.tf
  for module in key scoped-key; do
    grep -Fq 'resource "litellm_team" "consumer"' components/litellm/modules/$module/main.tf
    grep -Eq 'team_id += litellm_team.consumer.id' components/litellm/modules/$module/main.tf
    grep -Eq 'max_budget += var.max_budget' components/litellm/modules/$module/main.tf
  done
  grep -q 'value *= *litellm_key\.rotation\.generated_key' components/litellm/modules/key/outputs.tf
  local provider_version
  provider_version="$(jq -r .version components/litellm/provider-source-lock.json)"
  grep -Fq "version = \"$provider_version\"" components/litellm/modules/key/versions.tf
  grep -q 'sensitive *= *true' components/litellm/modules/key/outputs.tf
}

@test "OpenBao handoff owns only the LiteLLM key path" {
  grep -q 'dependency "ha_harness_key"' components/openbao/environments/home/ha-harness-litellm/terragrunt.hcl
  grep -Eq 'name[[:space:]]*=[[:space:]]*"home/ha-harness-litellm"' components/openbao/environments/home/ha-harness-litellm/terragrunt.hcl
  grep -Eq 'write_version[[:space:]]*=[[:space:]]*4$' components/openbao/environments/home/ha-harness-litellm/terragrunt.hcl
  grep -q 'variable "write_version"' components/openbao/modules/kv-secret/variables.tf
  ! grep -q 'variable "version"' components/openbao/modules/kv-secret/variables.tf
  ! grep -R -q 'HA_HARNESS_TOKEN' components/openbao
  grep -q 'skip_child_token *= *true' components/openbao/root.hcl
}

@test "Cognee gets a local-only LiteLLM key through OpenBao" {
  key_unit=components/litellm/environments/home/cognee-key/terragrunt.hcl
  vault_unit=components/openbao/environments/home/cognee-litellm/terragrunt.hcl
  policy=components/openbao/modules/runtime-secret-foundation/main.tf

  grep -Fq 'models                = ["bge-m3", "bge-reranker-v2-m3", "deepseek-v4.1-flash", "parakeet-tdt-v3", "whisper-pt-br"]' "$key_unit"
  grep -Fq 'consumer = "cognee"' "$key_unit"
  grep -Fq 'dependency "cognee_key"' "$vault_unit"
  grep -Fq 'name          = "lab/cognee-litellm"' "$vault_unit"
  grep -Fq 'LLM_API_KEY = dependency.cognee_key.outputs.key' "$vault_unit"
  grep -Fq 'path \"secret/data/lab/cognee-litellm\" { capabilities = [\"create\", \"update\", \"read\"] }' "$policy"
}

@test "Retired harness keys stay absent while hosted DeepSeek remains" {
  [ ! -e components/litellm/environments/home/deepseek-harness-key/terragrunt.hcl ]
  [ ! -e components/litellm/environments/home/aster-key/terragrunt.hcl ]
  ! grep -q deepseek-harness-litellm components/openbao/modules/runtime-secret-foundation/main.tf
  jq -e '
    .models as $models |
    $models["deepseek-v4.1-flash"] as $route |
    ([$models[] | select((.base_model | startswith("deepseek")) and (.model_api_base | startswith("https://")))] | length == 1) and
    ($route.base_model == "deepseek-v4.1-flash") and
    ($route.model_api_base == "https://opencode.ai/zen/go/v1") and
    ($route.model_api_key == "os.environ/OPENCODE_GO_KEY") and
    ($route.context_limit == 1000000) and
    ($route.output_limit == 384000) and
    ($route.input_modalities == ["text", "image"]) and
    $route.supports_vision and $route.supports_reasoning and $route.supports_tools and
    ($route.input_cost_per_million_tokens == 0.30) and
    ($route.output_cost_per_million_tokens == 1.20) and
    ($route.cache_read_input_cost_per_million_tokens == 0.006)
  ' components/litellm/environments/home/production/models.json
}

@test "HA harness key can call both Apollo endpoints and retain rollback routes" {
  key_unit=components/litellm/environments/home/ha-harness-key/terragrunt.hcl
  grep -Fq 'models                = ["ha-agent-qwen4b", "ha-pqnld", "parakeet-tdt-v3", "qwen4-basalt", "qwen4-basalt-pqnld", "tts-pt-br", "whisper-pt-br"]' "$key_unit"
}

@test "Voice gets the ASR alias and the production rewrite route" {
  key_unit=components/litellm/environments/home/voice-key/terragrunt.hcl
  vault_unit=components/openbao/environments/home/voice-litellm/terragrunt.hcl
  policy=components/openbao/modules/runtime-secret-foundation/main.tf

  grep -Eq 'key_alias[[:space:]]*=[[:space:]]*"svc-homelab-iac-voice-dictation-model-inference"$' "$key_unit"
  grep -Eq 'models[[:space:]]*=[[:space:]]*\["whisper-pt-br", "qwen4-basalt"\]$' "$key_unit"
  grep -Eq 'max_budget[[:space:]]*=[[:space:]]*25$' "$key_unit"
  grep -Eq 'budget_duration[[:space:]]*=[[:space:]]*"30d"$' "$key_unit"
  grep -Eq 'max_parallel_requests[[:space:]]*=[[:space:]]*2$' "$key_unit"
  grep -Eq 'rpm_limit[[:space:]]*=[[:space:]]*20$' "$key_unit"
  grep -Eq 'tpm_limit[[:space:]]*=[[:space:]]*1000000$' "$key_unit"
  grep -Eq 'consumer[[:space:]]*=[[:space:]]*"voice-dictation"$' "$key_unit"
  grep -Eq 'locality[[:space:]]*=[[:space:]]*"local"$' "$key_unit"
  grep -Eq 'store_prompts_in_spend_logs[[:space:]]*=[[:space:]]*"false"$' "$key_unit"
  grep -Fq 'modules//scoped-key' "$key_unit"
  grep -Fq 'dependency "voice_key"' "$vault_unit"
  grep -Fq 'config_path = "../../../../litellm/environments/home/voice-key"' "$vault_unit"
  grep -Eq 'mount[[:space:]]*=[[:space:]]*"secret"$' "$vault_unit"
  grep -Eq 'name[[:space:]]*=[[:space:]]*"home/voice-litellm"$' "$vault_unit"
  grep -Eq 'data[[:space:]]*=[[:space:]]*\{ VOICE_LITELLM_API_KEY = dependency.voice_key.outputs.key \}$' "$vault_unit"
  grep -Fq 'path \"secret/data/home/voice-litellm\" { capabilities = [\"create\", \"update\", \"read\"] }' "$policy"
  grep -Fq 'path \"secret/metadata/home/voice-litellm\" { capabilities = [\"read\"] }' "$policy"
  ! grep -Fxq 'components/litellm/environments/home/voice-key' tests/fixtures/drift-monitored-units.txt
  ! grep -Fxq 'components/openbao/environments/home/voice-litellm' tests/fixtures/drift-monitored-units.txt
}

@test "Workstation OCR review gets a scoped LiteLLM key through OpenBao" {
  key_unit=components/litellm/environments/home/ocr-review-key/terragrunt.hcl
  vault_unit=components/openbao/environments/home/ocr-review-litellm/terragrunt.hcl
  foundation=components/openbao/modules/runtime-secret-foundation/main.tf

  grep -Fq 'modules//scoped-key' "$key_unit"
  grep -Eq 'key_alias[[:space:]]*=[[:space:]]*"svc-homelab-iac-ocr-review-model-inference"' "$key_unit"
  grep -Eq 'models[[:space:]]*=[[:space:]]*\["codex-gpt-6.3-astra"\]' "$key_unit"
  grep -Eq 'max_budget[[:space:]]*=[[:space:]]*250$' "$key_unit"
  grep -Eq 'budget_duration[[:space:]]*=[[:space:]]*"1d"' "$key_unit"
  grep -Eq 'consumer[[:space:]]*=[[:space:]]*"ocr-review"' "$key_unit"

  grep -Fq 'dependency "ocr_review_key"' "$vault_unit"
  grep -Fq 'name          = "home/ocr-review-litellm"' "$vault_unit"
  grep -Fq 'LITELLM_OCR_API_KEY = dependency.ocr_review_key.outputs.key' "$vault_unit"

  grep -Fq 'path \"secret/data/home/ocr-review-litellm\" { capabilities = [\"create\", \"update\", \"read\"] }' "$foundation"
  grep -Fq 'path \"secret/metadata/home/ocr-review-litellm\" { capabilities = [\"read\"] }' "$foundation"
  grep -Fq 'resource "vault_policy" "endeavour_model_inference_reader"' "$foundation"
  grep -Fq 'token_policies = [vault_policy.github_token_reader.name, vault_policy.endeavour_model_inference_reader.name]' "$foundation"

  # The shared login must not widen either policy: one path, read-only.
  reader=$(sed -n '/resource "vault_policy" "endeavour_model_inference_reader"/,/^}/p' "$foundation")
  test "$(grep -Fc 'path "secret/data/home/ocr-review-litellm"' <<<"$reader")" -eq 1
  test "$(grep -Fc 'capabilities = ["read"]' <<<"$reader")" -eq 1
  ! grep -Eq 'create|update|delete|list|\*' <<<"$reader"
}

@test "Romozina can use one Apollo chat slot with no remote model grant" {
  unit=components/litellm/environments/home/romozina-key/terragrunt.hcl
  grep -Fxq '  models                = ["qwen4-basalt"]' "$unit"
  grep -Fxq '  max_parallel_requests = 1' "$unit"
  handoff=components/openbao/environments/home/romozina-litellm/terragrunt.hcl
  grep -Fq 'home/romozina-litellm' "$handoff"
  grep -Fq 'ROMOZINA_LITELLM_API_KEY = dependency.romozina_key.outputs.key' "$handoff"
  grep -Fq 'secret/data/home/romozina-litellm' components/openbao/modules/runtime-secret-foundation/main.tf
}

@test "Hermes team assignment changes only team ownership" {
  python3 - <<'PY'
import runpy
assign = runpy.run_path('components/litellm/environments/home/hermes-team/assign.py')['assign']
models = ['deepseek-v4.1-flash', 'codex-gpt-6.3-astra']
key = 'a' * 64
info = dict(key_alias='svc-homelab-iac-hermes-agent-model-inference', models=models,
            blocked=False, team_id=None, user_id=None, max_budget=250, budget_duration='1d')
writes = []
def request(path, payload=None):
    if path.startswith('/key/list'):
        return {'keys': [key], 'total_count': 1}
    if payload:
        assert path == '/key/update'
        writes.append(payload)
        info.update(payload)
    return {'info': dict(info)}
assign.__globals__['request'] = request
for unexpected in ([], models + ['qwen4-basalt']):
    try:
        assign('hermes', unexpected)
    except ValueError:
        continue
    raise AssertionError('unexpected grant accepted')
assign('hermes', models)
assign('hermes', models)
assert writes == [{'key': key, 'team_id': 'hermes'}]
PY
}

@test "Only three LiteLLM handoffs allow metadata updates" {
  python3 - <<'PY'
import json
from pathlib import Path

source = Path("components/openbao/modules/runtime-secret-foundation/main.tf").read_text()
writer = source.split('resource "vault_policy" "iac_writer" {', 1)[1].split("\n}", 1)[0]
expected = {"home/ha-harness-litellm", "home/romozina-litellm", "lab/cognee-litellm"}
seen = set()
for line in writer.splitlines():
    if "secret/metadata/" not in line:
        continue
    rule = json.loads(line.strip().rstrip(","))
    name = rule.split('"')[1].removeprefix("secret/metadata/")
    permissions = '["read", "update"]' if name in expected else '["read"]'
    assert rule == f'path "secret/metadata/{name}" {{ capabilities = {permissions} }}', name
    seen.add(name)
assert expected <= seen
PY
}
