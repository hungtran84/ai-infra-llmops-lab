# Promptfoo eval suite (Week 5)

Starter regression suite that hits the **LiteLLM Proxy** (OpenAI-compatible) to gate:

- Response quality (substring / basic assertions)
- Latency threshold
- Structured JSON output
- Guardrail / PII-style refusal behavior

## Prerequisites

```bash
# From repo root
cp compose/.env.example compose/.env   # if needed
make up

# Node.js 20+ recommended (npx downloads promptfoo)
node -v
```

## Environment

```bash
export OPENAI_API_BASE="http://127.0.0.1:4000/v1"
export OPENAI_API_KEY="${LITELLM_MASTER_KEY:-sk-lab-change-me-master}"
# Prefer a dedicated virtual key in real use:
# export OPENAI_API_KEY="$LITELLM_VIRTUAL_KEY"

export PROMPTFOO_CACHE_PATH="./.promptfoo-cache"
```

Model id under test defaults to `lab-default` (see `promptfooconfig.yaml`).

## Run

```bash
# From repo root
make evals-run

# Or:
cd evals
npx --yes promptfoo@0.103.0 eval -c promptfooconfig.yaml
npx --yes promptfoo@0.103.0 view   # optional UI
```

## Interpreting results

| Outcome | Action |
|---------|--------|
| All pass | Safe to promote model alias / prompt version |
| Latency fail | Do not promote; check host load / quantization / concurrency |
| JSON schema fail | Fix prompt or post-processing before agents consume output |
| Guardrail fail | Block — treat as Sev for change management |

Wire this command into CI after GitHub sync if you want PRs gated on evals (separate from docs Pages workflow).

## Extending

Add cases under `tests:` in `promptfooconfig.yaml`:

- Domain Q&A from your runbooks (with `rubric` / expected keywords)
- Multilingual Vietnamese + English prompts
- Tool-calling JSON contracts your OpenClaw flows expect
