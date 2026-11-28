#!/usr/bin/env python3
"""Offline contract for personal subscription routing and bounded key grants."""
import json
import runpy
from pathlib import Path

root = Path(__file__).resolve().parents[1]
script = runpy.run_path(str(root / 'scripts/codex-key-access.py'))
models = json.loads((root / 'components/litellm/environments/home/production/models.json').read_text())['models']
names, proposed = script['MODELS'], script['proposed']
desired, DESIRED, PERSONAL = script['desired'], script['DESIRED'], script['PERSONAL']
unchanged = script['unchanged']
for name in names:
    model = models[name]
    assert model['custom_llm_provider'] == 'chatgpt'
    assert model['base_model'] == name.removeprefix('codex-')
    assert model['model_api_key'] == model['model_api_base'] == ''
    assert model['context_limit'] == 272000
    assert model['probe_skip'] is True
    if name == 'codex-gpt-6.2-astra':
        assert model['mode'] == 'responses'
        assert json.loads(model['additional_litellm_params']['allowed_openai_params']) == ['reasoning_effort']
    else:
        assert model['mode'] == 'chat'
before = ['deepseek-flash-local', 'glm-5.3']
added = proposed(before, 'grant')
assert added == before + names
assert proposed(added, 'grant') == added
assert proposed(added, 'revoke') == before
assert before == ['deepseek-flash-local', 'glm-5.3']
for initial, action in [([], 'grant'), (['all-proxy-models'], 'grant'), (names, 'revoke'), (before, 'invalid')]:
    try:
        proposed(initial, action)
    except ValueError:
        pass
    else:
        raise AssertionError('Unsafe allowlist accepted')

# The three subscription keys each get the list their consumer actually uses,
# and every entry must exist in the declared catalogue.
assert set(DESIRED) == {
    PERSONAL,
    'svc-homelab-iac-hermes-agent-model-inference',
    'svc-homelab-iac-ocr-review-model-inference',
}
assert desired(PERSONAL) == names + ['deepseek-flash-local', 'deepseek-v4.1-flash', 'glm-5.3']
assert desired('svc-homelab-iac-hermes-agent-model-inference') == ['deepseek-v4.1-flash', 'codex-gpt-6.2-astra']
assert desired('svc-homelab-iac-ocr-review-model-inference') == ['codex-gpt-6.2-astra']
for alias in DESIRED:
    for name in DESIRED[alias]:
        assert name in models, f'{alias} grants undeclared model {name}'
    assert desired(alias) == desired(alias)
    desired(alias).append('mutated')
    assert 'mutated' not in desired(alias), 'desired() must return a copy'
try:
    desired('something-else')
except ValueError:
    pass
else:
    raise AssertionError('unknown alias accepted')

# A rename between the review read and the write must stop the update, even
# when the grant list is byte-identical.
assert unchanged({'key_alias': PERSONAL, 'models': names}, PERSONAL, names)
assert not unchanged({'key_alias': 'renamed', 'models': names}, PERSONAL, names)
assert not unchanged({'key_alias': PERSONAL, 'models': names + ['extra']}, PERSONAL, names)
print('PASS: four native OAuth routes; per-key subscription allowlists; alias-checked grants and rollback')
