# Week 1 — Model Serving & AI Gateway

**Goal:** Run local LLMs on Apple Silicon, place LiteLLM Proxy as the AI Gateway with routing, fallback, rate limits, and Redis cache; measure TTFT / throughput.

## Learning content

### Model Serving (Ollama / MLX)

- Pull models sized for your RAM (see [architecture](../architecture/overview.md)).
- Understand **quantization** (Q4/Q5/Q8): quality ↔ RAM ↔ speed trade-offs.
- Use the OpenAI-compatible API on `:11434` so the gateway has one uniform backend interface.

### AI Gateway (LiteLLM + Redis)

| Capability | Lab configuration |
|------------|-------------------|
| Multi-model routing | Aliases `fast`, `reasoning`, `embedding`, `lab-default` in `compose/litellm/config.yaml` |
| Fallback | Local failure → `cloud-fallback` |
| Retry / timeout | `router_settings` |
| Cache | Redis via `cache_params` |
| Auth | `LITELLM_MASTER_KEY` + virtual keys |

## Lab steps

1. Install Ollama (or an MLX server) and pull:
   ```bash
   ollama pull llama3.2:3b
   ollama pull nomic-embed-text
   # optional reasoning:
   ollama pull qwen2.5:14b
   ```
2. `cp compose/.env.example compose/.env` → edit secrets.
3. `make up` — verify `curl http://127.0.0.1:4000/health/liveliness`.
4. Call chat through the gateway (do not call Ollama directly from the app):
   ```bash
   curl http://127.0.0.1:4000/v1/chat/completions \
     -H "Authorization: Bearer $LITELLM_MASTER_KEY" \
     -H "Content-Type: application/json" \
     -d '{"model":"fast","messages":[{"role":"user","content":"ping"}],"max_tokens":32}'
   ```
5. Run notebook `notebooks/01_llm_benchmark_ttft.ipynb`:
   - Measure **TTFT** (time-to-first-token)
   - Measure **ITL** (inter-token latency)
   - Measure **tokens/sec**
   - Simulate fallback (temporarily stop Ollama if a cloud key is configured)

## Completion criteria

- [ ] At least one local chat model + embedding served through the Proxy
- [ ] Fallback configured correctly in the LiteLLM config
- [ ] TTFT p50/p95 table captured for `fast`
- [ ] Redis cache hits observable on repeated calls (logs / metrics)

## SRE notes

Treat the gateway like an **API edge**: every model-alias change is a small change request — record model tag, quantization, and benchmark date.
