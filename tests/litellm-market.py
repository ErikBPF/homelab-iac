"""Check the market estimate against synthetic daily totals."""
import json
import runpy
from pathlib import Path

root = Path(__file__).resolve().parents[1]
market = runpy.run_path(str(root / 'scripts/litellm-market.py'))
estimate = market['estimate']
metrics = dict(prompt_tokens=1000000, completion_tokens=0, cache_read_input_tokens=1000000,
               api_requests=1, spend=0.30)
rows = [dict(date=day, breakdown=dict(model_groups={'deepseek-v4.1-flash': dict(metrics=metrics)}))
        for day in ('2026-12-25', '2026-12-26')]
data = dict(results=rows, metadata=dict(total_api_requests=2))
result = estimate(data)
assert result['deepseek_low_usd'] == 0.006
assert round(result['deepseek_high_usd'], 6) == 0.009
assert result['deepseek_recorded_usd'] == 0.60
for invalid in ({'cache_read_input_tokens': 1000001}, {'api_requests': 2}):
    rows[0]['breakdown']['model_groups']['deepseek-v4.1-flash']['metrics'] = metrics | invalid
    try:
        estimate(data)
    except ValueError:
        continue
    raise AssertionError('Invalid aggregate accepted')

# The historical rate card and production budget rates agree at cutover.
models = json.loads((root / 'components/litellm/environments/home/production/models.json').read_text())['models']
for alias, rates in market['LOCAL'].items():
    assert (models[alias]['input_cost_per_million_tokens'],
            models[alias]['output_cost_per_million_tokens']) == rates, alias
assert models['whisper-pt-br']['input_cost_per_second'] == 0.04 / 3600
assert models['parakeet-tdt-v3']['input_cost_per_second'] == 0.000017
assert models['tts-pt-br']['input_cost_per_character'] == 0.000016
