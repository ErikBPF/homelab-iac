"""Attach only the existing Hermes key to its dedicated team."""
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


def assign(team, models):
    alias = 'svc-homelab-iac-hermes-agent-model-inference'
    listing = request('/key/list?page=1&size=100')
    if not team or len(listing['keys']) != listing['total_count']:
        raise ValueError('missing team or incomplete inventory')
    matches = []
    for key in listing['keys']:
        if not re.fullmatch('[a-f0-9]{64}', key):
            raise ValueError('unexpected identifier')
        info = request('/key/info?key=' + key)['info']
        if info['key_alias'] == alias:
            matches.append((key, info))
    [(key, before)] = matches
    if (set(before['models']) != set(models) or not models or before['blocked']
            or before['max_budget'] != 250 or before['budget_duration'] != '1d'
            or before['team_id'] not in (None, team) or before['user_id']):
        raise ValueError('unexpected Hermes settings')

    def verify(expected):
        current = request('/key/info?key=' + key)['info']
        fields = ('key_alias', 'models', 'max_budget', 'budget_duration', 'permissions',
                  'blocked', 'metadata', 'user_id', 'expires', 'rpm_limit', 'tpm_limit',
                  'max_parallel_requests', 'object_permission_id')
        if current['team_id'] != expected or any(current.get(k) != before.get(k) for k in fields):
            raise ValueError('unexpected change')

    if before['team_id'] is None:
        verify(None)
        request('/key/update', {'key': key, 'team_id': team})
    verify(team)


if __name__ == '__main__':
    try:
        assign(os.environ['TEAM_ID'], json.loads(os.environ['MODELS']))
    except Exception:
        raise SystemExit('Verify Hermes team and key settings before retry.') from None
