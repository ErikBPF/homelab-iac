"""Estimate replacement costs from LiteLLM UTC daily aggregates on stdin."""
import json
import sys
from collections import Counter
from datetime import date

# Snapshot and source links in docs/2026-12-28-litellm-market-pricing.md.
LOCAL = {
    'qwen4-basalt': (0.02, 0.15),
    'qwen4-basalt-pqnld': (0.02, 0.15),
    'ha-agent-qwen4b': (0.20, 0.20),
    'ha-pqnld': (0.20, 0.20),
    'bge-m3': (0.01, 0),
    'bge-reranker-v2-m3': (0.20, 0),
}


def estimate(data):
    totals = Counter()
    requests = 0
    for row in data['results']:
        weekday = date.fromisoformat(row['date']).weekday() < 5
        for name, entry in row['breakdown']['model_groups'].items():
            m = entry['metrics']
            requests += m['api_requests']
            prompt, output = m['prompt_tokens'], m['completion_tokens']
            if name in LOCAL:
                i, o = LOCAL[name]
                totals['local_token_usd'] += (prompt * i + output * o) / 1e6
            elif name == 'deepseek-v4.1-flash':
                cached = m['cache_read_input_tokens']
                if not 0 <= cached <= prompt:
                    raise ValueError('Invalid cache accounting')
                cost = ((prompt - cached) * 0.15 + cached * 0.003 + output * 0.60) / 1e6
                totals['deepseek_low_usd'] += cost
                totals['deepseek_high_usd'] += cost * (2 if weekday else 1)
                totals['deepseek_recorded_usd'] += m['spend']
            elif name in ('whisper-pt-br', 'parakeet-tdt-v3', 'tts-pt-br'):
                totals[name + '_unpriced_requests'] += m['api_requests']
    if requests != data['metadata']['total_api_requests'] or data['metadata'].get('has_more'):
        raise ValueError('Incomplete model group totals')
    return dict(totals, requests=requests)


if __name__ == '__main__':
    print(json.dumps(estimate(json.load(sys.stdin)), indent=2))
