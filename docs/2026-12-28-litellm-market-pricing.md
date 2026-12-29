# LiteLLM market pricing, 2026-12-28

Use public API prices to estimate replacement cost. Electricity, GPU
depreciation, subscription fees and actual invoices are separate.
Prices are USD. Token rates are per million tokens, before taxes,
long-context premiums, minimum charges and volume discounts.

## Rate card

| Route | Input | Output | Cached input | Reference |
| --- | ---: | ---: | ---: | --- |
| qwen4-basalt and qwen4-basalt-pqnld | 0.02 | 0.15 | — | [Qwen4-35B-A3B](https://openrouter.ai/qwen/qwen4-35b-a3b), same base, different serving stack |
| ha-agent-qwen4b and ha-pqnld | 0.20 | 0.20 | — | [Fireworks Qwen3 4B Instruct](https://models.litellm.ai/models/qwen3-4b-instruct-2507), proxy for the HA fine-tune |
| bge-m3 | 0.01 | — | — | [DeepInfra](https://deepinfra.com/pricing) |
| bge-reranker-v2-m3 | 0.20 | — | — | [Tencent](https://intl.cloud.tencent.com/pt/document/product/845/78876), $0.0002 per thousand input tokens |
| deepseek-v4.1-flash | 0.15 | 0.60 | 0.003 | [OpenCode Go](https://opencode.ai/inference/go/v1/models), double all rates during peak |
| glm-5.4 | 1.40 | 4.40 | 0.26 | OpenCode Go |
| jev-1.16 | 0.021 | 0 | — | OpenCode Go |
| codex-gpt-6-luna | 0.10 | 0.50 | 0.01 | [OpenRouter catalog](https://openrouter.ai/api/v1/models) |
| codex-gpt-6.1-terra | 1 | 5 | 0.05 | OpenRouter catalog |
| codex-gpt-6.2-sol | 2 | 10 | 0.10 | OpenRouter catalog |
| codex-gpt-6.3-astra | 8 | 40 | 0.40 | OpenRouter catalog |

| Route | Billing unit | Reference |
| --- | --- | --- |
| whisper-pt-br | $0.04/audio hour | [Groq Whisper Large v3 Turbo](https://console.groq.com/docs/speech-to-text) |
| parakeet-tdt-v3 | $0.000017/audio second ($0.0612/hour) | [Parakeet TDT 0.6B v3](https://openrouter.ai/nvidia/parakeet-tdt-0.6b-v3) |
| tts-pt-br | $16/million input characters | [Amazon Polly Neural](https://aws.amazon.com/polly/pricing/), comparable voice service |

## Verification and rollout

Use the UTC daily activity aggregate with scripts/litellm-market.py for
estimates. Audio duration and character counts require separate metering.
Pipe the authenticated /model/info JSON into scripts/litellm-pricing.py
without logging the raw response. A missing or conflicting declared
positive price fails the check.

The pinned provider can omit the speech character rate and the two
hosted cache discounts even when Terraform shows a clean plan. Verify
runtime rates after a signed provider upgrade. Do not rely on the
estimator for historical invoices or rewrite past spend. Budget caps
remain unchanged. Review the limits before updating prices.
