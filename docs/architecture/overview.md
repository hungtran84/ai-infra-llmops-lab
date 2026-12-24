# Six-layer architecture — Personal AI Lab

The lab is designed with an **SRE mindset**: separate control plane / data plane, measurable behavior, explicit fallback, and chaos-testable failure modes.

## Request flow

```mermaid
sequenceDiagram
  participant Agent as OpenClaw / Notebook
  participant GW as LiteLLM Proxy
  participant Cache as Redis
  participant Local as Ollama/MLX
  participant Cloud as Cloud fallback
  participant Obs as Langfuse + Prometheus

  Agent->>GW: chat/completions (virtual key)
  GW->>Cache: lookup
  alt cache hit
    Cache-->>GW: cached response
  else miss
    GW->>Local: route (fast / reasoning / embedding)
    alt local unhealthy / timeout
      GW->>Cloud: fallback
      Cloud-->>GW: response
    else ok
      Local-->>GW: stream tokens
    end
    GW->>Cache: store
  end
  GW-->>Agent: stream / JSON
  GW->>Obs: traces + metrics
```

## Diagrams

Hand-drawn diagrams generated with [Sketchy](https://github.com/ddkbs/sketchy). Sources: [`architecture.sketchy.txt`](../assets/diagrams/architecture.sketchy.txt), [`request-and-ops-flow.sketchy.txt`](../assets/diagrams/request-and-ops-flow.sketchy.txt).

### System architecture

![AI Infra & LLMOps Lab — System Architecture](../assets/diagrams/architecture.png)

Clients (notebooks, Promptfoo, n8n, OpenClaw) call the **LiteLLM Proxy** (`:4000`), which uses the **Redis** cache (`:6379`) and routes to **Ollama** on the macOS host (`:11434`, `llama3.2:3b`, `nomic-embed-text`) with a cloud fallback. Traces go to **Langfuse** (`:3000`) stored in **PostgreSQL + pgvector** (`:5432`); metrics are scraped by **Prometheus** (`:9090`) and shown in **Grafana** (`:3001`). The dashed path marks promotion to the IT Lab Kubernetes cluster via `k8s/overlays/it-lab`.

### Request, observability & power lifecycle flow

![Request, Observability & Power Lifecycle Flow](../assets/diagrams/request-and-ops-flow.png)

1. **Inference & cache path**: a client request hits LiteLLM, which looks up Redis. On a cache hit the cached response is returned; on a miss LiteLLM calls Ollama, stores the result in Redis, and returns it.
2. **Telemetry & evals** (dashed): LiteLLM sends traces to Langfuse (persisted in PostgreSQL + pgvector); Prometheus scrapes service metrics and Grafana visualizes them.
3. **MacBook power lifecycle**: `make suspend` brings the Compose stack down (volumes kept), unloads and stops Ollama, then stops OrbStack; `make resume` starts OrbStack, then Ollama, then the Compose stack (`make up`).

## Layer 1 — Model Serving

| Component | Role |
|-----------|------|
| **Ollama** | Serve GGUF models on Mac (simple OpenAI-compatible API on `:11434`) |
| **MLX** | Apple Silicon (Metal) optimized path; optionally expose an OpenAI-compatible wrapper |
| Quantization | `Q4_K_M` / `Q5` balance quality vs RAM; `Q8` when RAM allows |

**MacBook RAM sizing notes**

| RAM | Strategy |
|-----|----------|
| **16–24 GB** | One small chat model (3B–8B Q4) + embedding; disable heavy reasoning during benchmarks; keep Compose to gateway + Redis + Postgres |
| **32–64 GB+** | Run fast (7–14B) + reasoning (14–32B) + embedding concurrently; leave Grafana/Langfuse always on |

Always benchmark **TTFT** and **tokens/sec** on the real machine before locking a production-lab model choice.

## Layer 2 — AI Gateway (LiteLLM Proxy + Redis)

- **Multi-model routing**: aliases `fast`, `reasoning`, `embedding`, `lab-default`, `cloud-fallback`
- **Fallback / retry / timeout**: when Ollama is down or too slow → cloud
- **Rate limiting & virtual keys**: one key + budget per agent/workload
- **Redis cache**: cut cost and latency for repeated prompts

The gateway is the **only** entry point agents/notebooks should call — do not bypass straight to Ollama in a “production-like” lab.

## Layer 3 — Agent & Automation Runtime

- **OpenClaw** (or an equivalent OpenAI-compatible runtime) points `base_url` at LiteLLM
- **MCP tools**: scoped filesystem, read-only DB, SRE helpers
- **Human-in-the-loop** for writes, deploys, and outbound messaging
- **Token budgets** on the virtual key

See `compose/openclaw/README.md`.

## Layer 4 — Knowledge / RAG

- **PostgreSQL 16 + pgvector**: store documents/chunks + embeddings
- **Hybrid search**: `tsvector` (full-text) + cosine similarity
- **n8n**: automated ingest (watch folder / webhook / schedule) → chunk → embed via LiteLLM → upsert

Notebook: `notebooks/02_pgvector_hybrid_rag.ipynb`.

## Layer 5 — Observability & Evals

| Tool | Use for |
|------|---------|
| **Langfuse** | Trace prompts/completions, per-span latency, cost |
| **Prometheus + Grafana** | SRE metrics: request rate, errors, proxy-side latency |
| **Promptfoo** | Regression evals before changing models/prompts |

Sample SLOs live in the [SLO & Incident runbook](../runbooks/slo-and-incident.md).

## Layer 6 — Security & Access

- Never put `LITELLM_MASTER_KEY` into an agent
- Virtual keys per workload with `max_budget`
- Secrets via `.env` / K8s Secret templates (no hardcoding)
- Least-privilege sandbox for tools/MCP
- PII guardrails in evals (week 5)

## Stateless vs stateful on Kubernetes

| Prefer on IT Lab K8s | Keep local / managed |
|----------------------|----------------------|
| LiteLLM Proxy | Model weights (dedicated GPU/Metal node or Mac) |
| Redis (or managed) | Larger Postgres with backups |
| n8n (stateless workers) | Langfuse when persistence is heavy |
| Prometheus ServiceMonitor / KEDA / HTTPRoute | — |

Manifests: `k8s/base` + `k8s/overlays/it-lab`.
