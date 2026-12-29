#!/usr/bin/env python3
"""Full GLM 5.4 routing and bounded personal access; no live credentials."""
import json
import runpy
from pathlib import Path

root = Path(__file__).resolve().parents[1]
models = json.loads((root / 'components/litellm/environments/home/production/models.json').read_text())['models']
assert 'glm-5.4' in models, 'Full GLM 5.4 route is missing'
model = models['glm-5.4']
assert model['base_model'] == 'glm-5.4'
assert model['custom_llm_provider'] == 'openai'
assert model['model_api_base'] == 'https://opencode.ai/inference/go/openai/v1'
assert model['model_api_key'] == 'os.environ/OPENCODE_GO_KEY'
assert model['context_limit'] == 1000000
assert model['output_limit'] == 131072
assert model['input_cost_per_million_tokens'] == 1.4
assert model['output_cost_per_million_tokens'] == 4.4
assert model['cache_read_input_cost_per_million_tokens'] == 0.26
assert model['supports_reasoning'] and model['supports_tools']
assert model['probe_skip'] is True
assert model["input_modalities"] == ["text", "image", "pdf"]
assert not {"glm-5.3", "jev-1.14", "deepseek-flash-local"}.intersection(models)
jev = models["jev-1.16"]
assert jev["base_model"] == "jev-1.16"
assert jev["model_api_base"] == "https://opencode.ai/inference/go/systemone/v1"
assert jev["context_limit"] == 64000 and jev["input_cost_per_million_tokens"] == 0.021
assert 'glm-5.3-flash' not in models, 'The retired Flash route must not return'
allowlists = json.loads((root / 'tests/fixtures/litellm-discovery-allowlists.json').read_text())
assert 'glm-5.4' in allowlists['opencode']
assert 'glm-5.4' not in allowlists['hermes']

helper = runpy.run_path(str(root / 'scripts/codex-key-access.py'))
proposed = helper['proposed']
before = ['deepseek-v4.1-flash', *helper['MODELS']]
after = proposed(before, 'grant', 'glm-5.4')
assert after == [*before, 'glm-5.4']
assert proposed(after, 'grant', 'glm-5.4') == after
assert proposed(after, 'revoke', 'glm-5.4') == before
assert before == ['deepseek-v4.1-flash', *helper['MODELS']]
for models, action, scope in [([], 'grant', 'glm-5.4'), (['all-proxy-models'], 'grant', 'glm-5.4'),
                              (['glm-5.4'], 'revoke', 'glm-5.4'), (before, 'grant', 'other')]:
    try:
        proposed(models, action, scope)
    except ValueError:
        pass
    else:
        raise AssertionError('Unsafe grant accepted')
print('PASS: full GLM 5.4 route; personal-only, bounded, idempotent grant and rollback')

unit = root / 'components/litellm/environments/home/opencode-personal-key'
target = json.loads((unit / 'models.json').read_text())
assert target == helper['desired'](helper['PERSONAL'])
migrate = runpy.run_path(str(unit / 'grants.py'))['migrate']
state = dict(key_alias=helper['PERSONAL'], max_budget=250, budget_duration='1d',
             blocked=None, models=['glm-5.3', 'deepseek-flash-local', *before])
writes = []
def proxy(path, payload=None):
    if payload is not None:
        assert path == '/key/update'
        writes.append(payload)
        state['models'] = payload['models']
    return {'info': dict(state)}
migrate.__globals__['request'] = proxy
for unsafe in (target + ['jev-1.16'], target[1:], []):
    try:
        migrate('a' * 64, unsafe)
    except ValueError:
        continue
    raise AssertionError('unapproved delta accepted')
migrate('a' * 64, target)
migrate('a' * 64, target)
assert writes == [{'key': 'a' * 64, 'models': target}]
print('PASS: Terraform migration permits only the reviewed model delta')

assert 'before_hook "require_import"' in (unit / 'terragrunt.hcl').read_text()
validate = runpy.run_path(str(unit / 'require_import.py'))['validate']
for actions in (None, ['create'], ['delete', 'create'], ['update'], ['no-op']):
    changes = [] if actions is None else [
        dict(address='litellm_key.opencode', change=dict(actions=actions))]
    try:
        validate(dict(resource_changes=changes))
    except SystemExit:
        assert actions != ['no-op']
    else:
        assert actions == ['no-op']
print('PASS: personal key apply requires an imported, unchanged key')
