"""Check missing, duplicate, conflicting and rounded deployment rates."""
import runpy
from pathlib import Path

check = runpy.run_path(str(Path(__file__).resolve().parents[1] / 'scripts/litellm-pricing.py'))['check']
models = {'a': {'input_cost_per_million_tokens': 0.021, 'cache_read_input_cost_per_million_tokens': 0.003},
          'b': {'input_cost_per_character': 0, 'input_cost_per_second': 0.000017}}
a = {'model_name': 'a', 'model_info': {'input_cost_per_token': 2.1000000000000003e-8},
     'litellm_params': {'cache_read_input_token_cost': 3e-9}}
b = {'model_name': 'b', 'model_info': {'input_cost_per_second': 0.000017}}
assert check(models, [a, b]) == []
assert check(models, [a, b, b]) == ['b: duplicate deployment']
assert check(models, [a]) == ['b: missing deployment']
assert check(models, [a | {'litellm_params': {}}, b]) == ['a: cache_read_input_token_cost missing']
a['model_info']['cache_read_input_token_cost'] = 0
assert check(models, [a, b]) == ['a: cache_read_input_token_cost mismatch']
