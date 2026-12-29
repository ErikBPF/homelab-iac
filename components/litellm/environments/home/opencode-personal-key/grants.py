"""One-time migration of the imported personal key's grants."""
import json
import os
import re
import urllib.request


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def request(path, payload=None):
    base = os.environ['LITELLM_API_BASE']
    if base != 'https://litellm.homelab.pastelariadev.com':
        raise ValueError('unexpected proxy')
    req = urllib.request.Request(base + path,
        headers={'Authorization': 'Bearer ' + os.environ['LITELLM_API_KEY'],
                 'Content-Type': 'application/json'},
        data=None if payload is None else json.dumps(payload).encode())
    with urllib.request.build_opener(NoRedirect).open(req, timeout=30) as response:
        return json.load(response)


def migrate(target, models):
    if not re.fullmatch('[a-f0-9]{64}', target):
        raise ValueError('invalid key identifier')
    path = '/key/info?key=' + target
    before = request(path)['info']
    if (before['key_alias'] != 'opencode-20260713' or before['max_budget'] != 250
            or before['budget_duration'] != '1d' or before['blocked']):
        raise ValueError('unexpected key settings')
    old = set(before['models'])
    if old == set(models):
        return
    retired = {'glm-5.3', 'deepseek-flash-local'}
    if (not retired <= old or set(models) != (old - retired) | {'glm-5.4'}
            or len(models) != len(set(models)) or 'all-proxy-models' in models):
        raise ValueError('unexpected grant delta')
    fields = ('key_alias', 'max_budget', 'budget_duration', 'metadata', 'permissions',
              'user_id', 'team_id', 'expires', 'blocked', 'rpm_limit', 'tpm_limit',
              'max_parallel_requests', 'model_max_budget', 'model_rpm_limit', 'model_tpm_limit')
    def verify(expected):
        current = request(path)['info']
        if (current['models'] != expected or
                any(before.get(k) != current.get(k) for k in fields)):
            raise ValueError('unexpected change')
    verify(before['models'])
    request('/key/update', {'key': target, 'models': models})
    verify(models)


if __name__ == '__main__':
    try:
        migrate(os.environ['TARGET_ID'], json.loads(os.environ['MODELS']))
    except Exception:
        raise SystemExit('OpenCode grant migration failed. Verify key settings before retry.') from None
