# AI Infra / LLMOps Lab

Personal **6-week** lab for a Senior SRE focusing ~70% on **LLMOps / AI Infrastructure** and ~30% on **Applied AI / Agentic AI**.

Documentation, navigation, and notebook markdown are in **English**. Code, YAML, Makefiles, and inline comments stay in English as well.

- Origin: `hungts/ai-infra-llmops-lab`
- GitHub-ready mirror target: `hungtran84/ai-infra-llmops-lab` (see [docs/guides/github-sync.md](docs/guides/github-sync.md))

## Six-layer architecture

```mermaid
flowchart TB
  subgraph L6["6. Security & Access"]
    KEYS[Virtual API keys / budgets]
    SBX[Sandbox & HITL]
  end
  subgraph L5["5. Observability & Evals"]
    LF[Langfuse]
    PG[Prometheus / Grafana]
    PF[Promptfoo]
  end
  subgraph L4["4. Knowledge / RAG"]
    N8N[n8n]
    PGV[(PostgreSQL + pgvector)]
  end
  subgraph L3["3. Agent & Automation"]
    OC[OpenClaw + MCP]
  end
  subgraph L2["2. AI Gateway"]
    LL[LiteLLM Proxy]
    RD[(Redis)]
  end
  subgraph L1["1. Model Serving"]
    OL[Ollama / MLX]
    CL[Cloud fallback]
  end
  OC --> LL
  N8N --> PGV
  N8N --> LL
  LL --> RD
  LL --> OL
  LL --> CL
  LL --> LF
  LL --> PG
  PF --> LL
  KEYS --> LL
  SBX --> OC
```

Full write-up: [docs/architecture/overview.md](docs/architecture/overview.md) · MkDocs site: `make docs-serve`

## Diagrams

Hand-drawn diagrams generated with [Sketchy](https://github.com/ddkbs/sketchy). Sources: [`architecture.sketchy.txt`](docs/assets/diagrams/architecture.sketchy.txt), [`request-and-ops-flow.sketchy.txt`](docs/assets/diagrams/request-and-ops-flow.sketchy.txt).

### System architecture

![AI Infra & LLMOps Lab — System Architecture](docs/assets/diagrams/architecture.png)

Clients (notebooks, Promptfoo, n8n, OpenClaw) call the **LiteLLM Proxy** (`:4000`), which uses the **Redis** cache (`:6379`) and routes to **Ollama** on the macOS host (`:11434`, `llama3.2:3b`, `nomic-embed-text`) with a cloud fallback. Traces go to **Langfuse** (`:3000`) stored in **PostgreSQL + pgvector** (`:5432`); metrics are scraped by **Prometheus** (`:9090`) and shown in **Grafana** (`:3001`). The dashed path marks promotion to the IT Lab Kubernetes cluster via `k8s/overlays/it-lab`.

### Request, observability & power lifecycle flow

![Request, Observability & Power Lifecycle Flow](docs/assets/diagrams/request-and-ops-flow.png)

1. **Inference & cache path**: a client request hits LiteLLM, which looks up Redis. On a cache hit the cached response is returned; on a miss LiteLLM calls Ollama, stores the result in Redis, and returns it.
2. **Telemetry & evals** (dashed): LiteLLM sends traces to Langfuse (persisted in PostgreSQL + pgvector); Prometheus scrapes service metrics and Grafana visualizes them.
3. **MacBook power lifecycle**: `make suspend` brings the Compose stack down (volumes kept), unloads and stops Ollama, then stops OrbStack; `make resume` starts OrbStack, then Ollama, then the Compose stack (`make up`).

## Quickstart

```bash
# 1) Environment
cp compose/.env.example compose/.env
# edit secrets in compose/.env

# 2) Host model server (example: Ollama on Apple Silicon)
# ollama serve
# ollama pull llama3.2:3b && ollama pull nomic-embed-text

# 3) Start lab stack
make up

# 4) Docs
make docs-serve    # http://127.0.0.1:8000
make docs-build    # strict build

# 5) Validate configs / notebooks / docs
make validate

# 6) Stop
make down

# 7) Free Mac resources when pausing the lab (keeps volumes, compose/.env, Ollama models)
make suspend              # alias: make stop
make suspend STOP_ORBSTACK=0   # keep OrbStack running
make resume               # start OrbStack, Ollama, and the lab stack again
```

Demo videos (English narration and subtitles, recorded from real runs), playable inline on the docs site:

- [`make suspend` demo](https://hungtran84.github.io/ai-infra-llmops-lab/#demo-videos) ([MP4 in this repo](docs/assets/videos/make-suspend-demo.mp4))
- [`make resume` demo](https://hungtran84.github.io/ai-infra-llmops-lab/#demo-videos) ([MP4 in this repo](docs/assets/videos/make-resume-demo.mp4))

| Target | Purpose |
|--------|---------|
| `make up` / `make down` | Start / stop Compose stack |
| `make suspend` / `make stop` | Suspend Compose stack, unload/stop Ollama, stop OrbStack (data preserved) |
| `make resume` | Start OrbStack, Ollama, and the Compose stack again |
| `make docs-serve` / `make docs-build` | MkDocs Material |
| `make validate` | YAML + notebooks + `mkdocs build --strict` |
| `make evals-run` | Promptfoo against LiteLLM |
| `make k8s-validate` | `kubectl kustomize` overlay |

| Service | Default URL |
|---------|-------------|
| LiteLLM Proxy | http://localhost:4000 |
| Langfuse | http://localhost:3000 |
| n8n | http://localhost:5678 |
| Prometheus | http://localhost:9090 |
| Grafana | http://localhost:3001 |

## Repository layout

```text
compose/          Docker Compose: litellm, redis, postgres/pgvector, langfuse, n8n, prometheus, grafana
k8s/              Kustomize base + overlays/it-lab (Gateway, KEDA sample, ServiceMonitor)
docs/             MkDocs Material (weeks 1–6 roadmap, runbooks, GitHub sync)
notebooks/        TTFT benchmark + hybrid RAG
evals/            Promptfoo starter suite
.github/workflows GitHub Pages deploy (after GitHub sync)
scripts/          validate.sh, lab-power.sh (suspend / resume)
```

## Roadmap (6 weeks)

1. Model Serving (Ollama/MLX) & AI Gateway (LiteLLM + Redis)
2. Observability & SRE metrics (Langfuse + Prometheus/Grafana + SLO)
3. RAG & knowledge pipeline (pgvector + n8n)
4. Agent runtime (OpenClaw + MCP, sandbox, budgets)
5. Evals & guardrails (Promptfoo regression gate)
6. Productize, K8s deploy & chaos / AAR

Details: [docs/roadmap/index.md](docs/roadmap/index.md)

## Sync to GitHub later

This repo is **100% standard Git** — no proprietary lock-in. When you are ready:

1. Create empty `hungtran84/ai-infra-llmops-lab` on GitHub
2. `git remote add github git@github.com:hungtran84/ai-infra-llmops-lab.git`
3. `git push -u github main`
4. Enable **Settings → Pages → Source: GitHub Actions**

Step-by-step: [docs/guides/github-sync.md](docs/guides/github-sync.md)

## Hardware notes

- **MacBook 16–24 GB**: small quantized chat (3B–8B) + embedding; keep Compose lean while benchmarking.
- **32–64 GB+**: fast + reasoning models concurrently with full observability stack.

## License

Lab materials for personal / internal learning. Add an SPDX license file if you publish publicly.
