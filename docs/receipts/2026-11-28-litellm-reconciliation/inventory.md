# Live LiteLLM model inventory

Observed 2026-11-28T23:52:13.993120+00:00. 43 deployments, 34 aliases; 16 aliases declared in IaC.

Full IDs and backend model names: [inventory.json](inventory.json). Exact candidate batches: [reconciliation.json](reconciliation.json).

| Alias | Live deployments | Proposed disposition |
| --- | ---: | --- |
| `apollo-deepseek-v41-flash` | 1 | Resolve supplemental owner before retirement |
| `apollo-qwen38-27b` | 1 | Resolve supplemental owner before retirement |
| `bge-m3` | 2 | Keep tracked deployment; retire duplicate by ID |
| `bge-reranker-v2-m3` | 2 | Keep tracked deployment; retire duplicate by ID |
| `codex-gpt-5.6-luna` | 1 | Retire 1 tracked |
| `codex-gpt-5.6-sol` | 1 | Retire 1 tracked |
| `codex-gpt-5.6-terra` | 1 | Retire 1 tracked |
| `codex-gpt-6-astra` | 1 | Retire 1 tracked |
| `codex-gpt-6-luna` | 1 | Keep tracked deployment |
| `codex-gpt-6.1-terra` | 1 | Keep tracked deployment |
| `codex-gpt-6.2-astra` | 1 | Keep tracked deployment |
| `codex-gpt-6.2-sol` | 1 | Keep tracked deployment |
| `deepseek-flash-local` | 1 | Keep tracked deployment |
| `deepseek-v4.1-flash` | 1 | Keep tracked deployment |
| `glm-5.3` | 1 | Keep tracked deployment |
| `glm-5.3-flash` | 1 | Retire 1 tracked |
| `ha-agent-qwen4b` | 1 | Keep tracked deployment |
| `ha-pqnld` | 1 | Keep tracked deployment |
| `jev-1.14` | 1 | Keep tracked deployment |
| `kimi-k2-code` | 2 | Retire 1 tracked and 1 outside-state duplicate |
| `mimo` | 2 | Retire 1 tracked and 1 outside-state duplicate |
| `mimo-pro` | 2 | Retire 1 tracked and 1 outside-state duplicate |
| `minimax-m2` | 2 | Retire 1 tracked and 1 outside-state duplicate |
| `parakeet-tdt-v3` | 1 | Keep tracked deployment |
| `qwen-chat` | 1 | Retire 1 tracked |
| `qwen-jev` | 1 | Retire 1 tracked |
| `qwen-pqnld` | 1 | Keep tracked deployment |
| `qwen3-max` | 2 | Retire 1 tracked and 1 outside-state duplicate |
| `qwen3.8-27b` | 1 | Retire 1 tracked |
| `qwen3.8-flash` | 1 | Retire 1 tracked |
| `qwen3.8-flash-next` | 1 | Keep tracked deployment |
| `voice-transcribe` | 1 | Retire 1 tracked |
| `whisper-pt-br` | 2 | Keep tracked deployment; retire duplicate by ID |
| `zen-free-pickle` | 2 | Retire 1 tracked and 1 outside-state duplicate |

No models were deleted. The production plan contains 16 tracked retirements. Eleven additional rows are outside production state.
