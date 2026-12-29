"""Compare declared prices with authenticated LiteLLM /model/info JSON on stdin."""
import json
import math
import sys
from pathlib import Path

FIELDS = {
    'input_cost_per_million_tokens': ('input_cost_per_token', 1e6),
    'output_cost_per_million_tokens': ('output_cost_per_token', 1e6),
    'cache_read_input_cost_per_million_tokens': ('cache_read_input_token_cost', 1e6),
    'input_cost_per_character': ('input_cost_per_character', 1),
    'input_cost_per_second': ('input_cost_per_second', 1),
}


def check(models, deployments):
    errors = []
    for alias, model in models.items():
        matches = [r for r in deployments if r['model_name'] == alias]
        if len(matches) != 1:
            errors.append(f"{alias}: {'duplicate' if matches else 'missing'} deployment")
            continue
        for field, (param, scale) in FIELDS.items():
            if model.get(field) is None:
                continue
            expected = model[field] / scale
            rates = [(matches[0].get(section) or {}).get(param)
                     for section in ('model_info', 'litellm_params')]
            present = [r for r in rates if r is not None]
            if not present and expected:
                errors.append(f'{alias}: {param} missing')
            elif any(type(r) not in (float, int) or not math.isclose(r, expected) for r in present):
                errors.append(f'{alias}: {param} mismatch')
    return errors


if __name__ == '__main__':
    root = Path(__file__).resolve().parents[1]
    manifest = root / 'components/litellm/environments/home/production/models.json'
    errors = check(json.loads(manifest.read_text())['models'], json.load(sys.stdin)['data'])
    for error in errors:
        print(error)
    sys.exit(int(bool(errors)))
