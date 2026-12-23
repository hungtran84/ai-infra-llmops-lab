# OpenClaw → LiteLLM Proxy (Week 4)

Point OpenClaw (or any OpenAI-compatible agent runtime) at the local LiteLLM Proxy
instead of calling Ollama/cloud providers directly. This keeps routing, fallback,
rate limits, Redis cache, and Langfuse tracing in one control plane.

## Prerequisites

1. Lab stack running: `make up`
2. Host Ollama/MLX serving at least one chat model
3. A **dedicated virtual API key** for the agent (do not reuse the master key)

### Create a virtual key (example)

```bash
curl -s http://127.0.0.1:4000/key/generate \
  -H "Authorization: Bearer ${LITELLM_MASTER_KEY}" \
  -H "Content-Type: application/json" \
  -d '{
    "key_alias": "openclaw-lab",
    "models": ["lab-default", "fast", "reasoning"],
    "max_budget": 5.0,
    "budget_duration": "1d",
    "metadata": {"owner": "openclaw", "env": "local-lab"}
  }'
```

Store the returned key in your shell / secret manager as `OPENCLAW_LITELLM_KEY`.

## Sample provider config

OpenClaw provider settings (conceptual; adapt to your OpenClaw version):

```yaml
# openclaw.providers.yaml (example)
providers:
  litellm-lab:
    type: openai_compatible
    base_url: http://127.0.0.1:4000/v1
    api_key_env: OPENCLAW_LITELLM_KEY
    default_model: lab-default
    models:
      - lab-default
      - fast
      - reasoning
    timeout_seconds: 90
    max_tokens: 2048
```

Environment:

```bash
export OPENCLAW_LITELLM_KEY="sk-...."   # virtual key only
export OPENAI_BASE_URL="http://127.0.0.1:4000/v1"
export OPENAI_API_KEY="${OPENCLAW_LITELLM_KEY}"
```

## Safe tool boundaries (least privilege)

| Boundary | Recommendation |
|---|---|
| Filesystem | Allow only a sandboxed workspace dir (e.g. `~/lab/openclaw-workspace`) |
| Network | Deny arbitrary egress; allow LiteLLM Proxy + approved MCP servers only |
| Shell | Prefer MCP tools over raw shell; require human approval for destructive commands |
| Secrets | Never inject `LITELLM_MASTER_KEY` into the agent; use a budgeted virtual key |
| Token budget | Cap `max_tokens` per turn and daily spend on the virtual key |
| Human-in-the-loop | Require confirmation for writes, PRs, deploys, and external messaging |

## MCP integration sketch

```text
OpenClaw
  └─ LLM calls ──► LiteLLM Proxy (:4000) ──► Ollama/MLX | cloud-fallback
  └─ Tools via MCP
        ├─ filesystem (scoped path)
        ├─ postgres (read-only DSN for RAG lookups)
        └─ custom SRE tools (kubectl get, runbook search) — no cluster-admin
```

## Smoke test

```bash
curl -s http://127.0.0.1:4000/v1/chat/completions \
  -H "Authorization: Bearer ${OPENCLAW_LITELLM_KEY}" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "lab-default",
    "messages": [{"role": "user", "content": "Reply with OK"}],
    "max_tokens": 16
  }'
```

Then verify the trace appears in Langfuse (`http://localhost:3000`) and metrics in Grafana (`http://localhost:3001`).
