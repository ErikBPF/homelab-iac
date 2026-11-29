#!/usr/bin/env python3
"""Reconcile, grant or revoke subscription routes inside LiteLLM.

`apply` writes the allowlist a key's consumer actually uses. `grant`/`revoke`
stay for the personal profile, whose list also carries the metered GLM route.
`apply` also sets the three subscription keys to a $250 daily budget.
No action rotates credentials.
"""
import json
import os
import re
import sys
import urllib.request

MODELS = ['codex-' + base for base in (
    'gpt-6.2-astra', 'gpt-6.2-sol', 'gpt-6.1-terra', 'gpt-6-luna',
)]

PERSONAL = 'opencode-20260713'

# Every key that may draw on the subscription, with the list its consumer
# uses. `apply` sets exactly this: retired aliases disappear instead of
# lingering as dead grants after the catalogue drops them.
DESIRED = {
    PERSONAL: MODELS + ['deepseek-flash-local', 'deepseek-v4.1-flash', 'glm-5.3'],
    # Daedalus reviews on Astra and keeps DeepSeek as its container default.
    'svc-homelab-iac-hermes-agent-model-inference': ['deepseek-v4.1-flash', 'codex-gpt-6.2-astra'],
    # The OCR candidate pass is advisory and astra-only by decision.
    'svc-homelab-iac-ocr-review-model-inference': ['codex-gpt-6.2-astra'],
}


def desired(alias):
    try:
        allowed = DESIRED[alias]
    except KeyError:
        raise ValueError('Unexpected key alias: ' + alias)
    if not allowed or 'all-proxy-models' in allowed:
        raise ValueError('Refusing empty or unrestricted allowlist')
    return list(allowed)


def proposed(models, action, scope='codex'):
    if action not in ('grant', 'revoke'):
        raise ValueError('Expected grant or revoke')
    if scope not in ('codex', 'glm-5.3'):
        raise ValueError('Expected codex or glm-5.3 scope')
    allowed = MODELS if scope == 'codex' else ['glm-5.3']
    if not models or 'all-proxy-models' in models:
        raise ValueError('Expected bounded personal model access')
    result = (models + [name for name in allowed if name not in models]
              if action == 'grant' else [name for name in models if name not in allowed])
    if not result:
        raise ValueError('Refusing empty allowlist: LiteLLM treats it as unrestricted')
    return result


def request(path, payload=None):
    req = urllib.request.Request('http://127.0.0.1:4000' + path,
        headers={'Authorization': 'Bearer ' + os.environ['LITELLM_MASTER_KEY'],
                 'Content-Type': 'application/json'},
        data=None if payload is None else json.dumps(payload).encode())
    with urllib.request.urlopen(req, timeout=30) as response:
        return json.load(response)


def main(action, fingerprint, scope='codex'):
    if action not in ('apply', 'grant', 'revoke'):
        raise ValueError('Expected apply, grant or revoke')
    if not re.fullmatch('[0-9a-f]{64}', fingerprint):
        raise ValueError('Expected SHA256 key fingerprint')
    path = '/key/info?key=' + fingerprint
    info = request(path)['info']
    alias = info['key_alias']
    if alias not in DESIRED:
        raise ValueError('Unexpected key alias: ' + alias)
    if action == 'apply':
        after = desired(alias)
    else:
        if alias != PERSONAL:
            raise ValueError('grant and revoke only apply to ' + PERSONAL)
        after = proposed(info['models'], action, scope)
    updates = {'models': after}
    if action == 'apply':
        updates.update(max_budget=250, budget_duration='1d')
    before = {field: info.get(field) for field in updates}
    changes = {field: value for field, value in updates.items() if before[field] != value}
    if changes:
        current = request(path)['info']
        if (not unchanged(current, alias, info['models']) or
                any(current.get(field) != value for field, value in before.items())):
            raise ValueError('Key grants changed during review')
        request('/key/update', {'key': fingerprint, **changes})
    current = request(path)['info']
    if (not unchanged(current, alias, after) or
            any(current.get(field) != value for field, value in updates.items())):
        raise ValueError('Key grant verification failed')
    print(json.dumps({'action': action, 'key_alias': alias, **updates}))


def unchanged(info, alias, models):
    """True only while the key still has the alias and grants we reviewed."""
    return info['key_alias'] == alias and info['models'] == models


if __name__ == '__main__':
    main(*sys.argv[1:])
