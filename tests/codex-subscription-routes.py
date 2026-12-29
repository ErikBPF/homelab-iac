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
grants = json.loads((root / "tests/fixtures/litellm-discovery-allowlists.json").read_text())
assert grants["opencode"] == sorted(desired(PERSONAL)), "OpenCode grants differ from key policy"
assert grants["hermes"] == sorted(desired("svc-homelab-iac-hermes-agent-model-inference")), "Hermes grants differ from key policy"
for name in names:
    model = models[name]
    assert model['custom_llm_provider'] == 'chatgpt'
    assert model['base_model'] == name.removeprefix('codex-')
    assert model['model_api_key'] == model['model_api_base'] == ''
    assert model['context_limit'] == 272000
    assert model['probe_skip'] is True
    if name == 'codex-gpt-6.3-astra':
        assert model['mode'] == 'responses'
        assert json.loads(model['additional_litellm_params']['allowed_openai_params']) == ['reasoning_effort']
    else:
        assert model['mode'] == 'chat'
before = ['glm-5.4']
added = proposed(before, 'grant')
assert added == before + names
assert proposed(added, 'grant') == added
assert proposed(added, 'revoke') == before
assert before == ['glm-5.4']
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
assert desired(PERSONAL) == names + ['deepseek-v4.1-flash', 'glm-5.4']
assert desired('svc-homelab-iac-hermes-agent-model-inference') == ['deepseek-v4.1-flash', 'codex-gpt-6.3-astra']
assert desired('svc-homelab-iac-ocr-review-model-inference') == ['codex-gpt-6.3-astra']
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
# Reconciliation must update budgets even when model permissions already match,
# leave rate limits untouched, and reject a concurrent budget edit.
main = script['main']
original_request = main.__globals__['request']
service = 'svc-homelab-iac-hermes-agent-model-inference'
for alias in DESIRED.keys() - {PERSONAL}:
    state = {'key_alias': alias, 'models': desired(alias),
             'max_budget': 200, 'budget_duration': '7d', 'rpm_limit': 77}
    writes = []
    reads = [0]
    def request(path, payload=None):
        if payload is None:
            reads[0] += 1
            return {'info': dict(state)}
        writes.append(dict(payload))
        state.update({k: v for k, v in payload.items() if k != 'key'})
        return {}
    main.__globals__['request'] = request
    main('apply', 'a' * 64)
    assert len(writes) == 1, 'budget-only drift must trigger an update'
    assert writes[0] == {'key': 'a' * 64,
                         'max_budget': 250, 'budget_duration': '1d'}
    assert state['rpm_limit'] == 77
    main('apply', 'a' * 64)
    assert len(writes) == 1, 'converged settings must not be rewritten'

state = {'key_alias': service, 'models': desired(service),
         'max_budget': 200, 'budget_duration': '1d'}
reads = [0]
def concurrent_request(path, payload=None):
    assert payload is None, 'concurrent edits must stop before a write'
    reads[0] += 1
    if reads[0] == 2:
        state['max_budget'] = 10
    return {'info': dict(state)}
main.__globals__['request'] = concurrent_request
try:
    main('apply', 'a' * 64)
except ValueError:
    pass
else:
    raise AssertionError('concurrent budget change accepted')
main.__globals__['request'] = original_request

# A revocation after the last read must survive a budget-only write.
state = {'key_alias': service, 'models': desired(service),
         'max_budget': 200, 'budget_duration': '1d'}
revoked = state['models'][-1]
def revoke_during_write(path, payload=None):
    if payload is None:
        return {'info': dict(state)}
    state['models'] = [name for name in state['models'] if name != revoked]
    state.update({k: v for k, v in payload.items() if k != 'key'})
    return {}
main.__globals__['request'] = revoke_during_write
try:
    main('apply', 'a' * 64)
except ValueError:
    pass
else:
    raise AssertionError('concurrent model revocation was overwritten')
assert revoked not in state['models']
assert state['max_budget'] == 250
main.__globals__['request'] = original_request

# The imported personal key has only one writer.
state = {'key_alias': PERSONAL, 'models': ['deepseek-v4.1-flash'],
         'max_budget': 9, 'budget_duration': '7d'}
writes = []
def grant_request(path, payload=None):
    if payload is None:
        return {'info': dict(state)}
    writes.append(dict(payload))
    state.update({k: v for k, v in payload.items() if k != 'key'})
    return {}
main.__globals__['request'] = grant_request
for action in ('apply', 'grant', 'revoke'):
    try:
        main(action, 'a' * 64)
    except ValueError as error:
        assert 'Terraform' in str(error)
    else:
        raise AssertionError('personal key write accepted')
assert not writes
main.__globals__['request'] = original_request
print('PASS: native OAuth routes; bounded grants; daily $250 budgets; concurrent-edit guard')
