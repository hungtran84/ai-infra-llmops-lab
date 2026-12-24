# AI Infra / LLMOps Lab

A personal **6-week** lab for Senior SREs shifting focus toward **LLMOps / AI Infrastructure (~70%)** and **Applied AI / Agentic AI (~30%)**.

This repository is a **product-like lab**: Docker Compose on a MacBook Pro (Apple Silicon), Kubernetes deployments on an IT Lab cluster, plus a roadmap, runbooks, benchmark notebooks, and an eval suite.

## Learning goals

- Run and measure local LLMs (Ollama / MLX) with quantization sized for your RAM.
- Put an **AI Gateway** (LiteLLM Proxy + Redis) at the center of the control plane: routing, fallback, rate limits, and cache.
- Observe the system with **Langfuse + Prometheus/Grafana**; define SLOs (p95 TTFT, error rate, fallback rate, token cost).
- Build a **RAG** pipeline (PostgreSQL + pgvector + n8n).
- Connect an **agent runtime** (OpenClaw) via MCP with least privilege and human-in-the-loop.
- Gate model/prompt changes with **Promptfoo** evals and guardrails.
- Package stateless components onto Kubernetes and run chaos / failover drills.

## Six-layer architecture (summary)

```mermaid
flowchart TB
  subgraph L6["6. Security & Access"]
    KEYS[Virtual API keys / budgets]
    SBX[Sandbox & HITL]
  end

  subgraph L5["5. Observability & Evals"]
    LF[Langfuse tracing]
    PG[Prometheus / Grafana]
    PF[Promptfoo evals]
  end

  subgraph L4["4. Knowledge / RAG"]
    N8N[n8n ingestion]
    PGV[(PostgreSQL + pgvector)]
  end

  subgraph L3["3. Agent & Automation Runtime"]
    OC[OpenClaw + MCP tools]
  end

  subgraph L2["2. AI Gateway"]
    LL[LiteLLM Proxy]
    RD[(Redis cache)]
  end

  subgraph L1["1. Model Serving"]
    OL[Ollama / MLX on Mac]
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

Layer details: [Architecture overview](architecture/overview.md).

## Diagrams

Hand-drawn diagrams generated with [Sketchy](https://github.com/ddkbs/sketchy). Sources: [`architecture.sketchy.txt`](assets/diagrams/architecture.sketchy.txt), [`request-and-ops-flow.sketchy.txt`](assets/diagrams/request-and-ops-flow.sketchy.txt).

### System architecture

![AI Infra & LLMOps Lab — System Architecture](assets/diagrams/architecture.png)

Clients (notebooks, Promptfoo, n8n, OpenClaw) call the **LiteLLM Proxy** (`:4000`), which uses the **Redis** cache (`:6379`) and routes to **Ollama** on the macOS host (`:11434`, `llama3.2:3b`, `nomic-embed-text`) with a cloud fallback. Traces go to **Langfuse** (`:3000`) stored in **PostgreSQL + pgvector** (`:5432`); metrics are scraped by **Prometheus** (`:9090`) and shown in **Grafana** (`:3001`). The dashed path marks promotion to the IT Lab Kubernetes cluster via `k8s/overlays/it-lab`.

### Request, observability & power lifecycle flow

![Request, Observability & Power Lifecycle Flow](assets/diagrams/request-and-ops-flow.png)

1. **Inference & cache path**: a client request hits LiteLLM, which looks up Redis. On a cache hit the cached response is returned; on a miss LiteLLM calls Ollama, stores the result in Redis, and returns it.
2. **Telemetry & evals** (dashed): LiteLLM sends traces to Langfuse (persisted in PostgreSQL + pgvector); Prometheus scrapes service metrics and Grafana visualizes them.
3. **MacBook power lifecycle**: `make suspend` brings the Compose stack down (volumes kept), unloads and stops Ollama, then stops OrbStack; `make resume` starts OrbStack, then Ollama, then the Compose stack (`make up`).

## 6-week roadmap

| Week | Theme | Primary deliverable |
|------|--------|---------------------|
| 1 | Model Serving & AI Gateway | Ollama/MLX + LiteLLM routing/fallback/benchmark |
| 2 | Observability & SRE Metrics | Langfuse + Grafana SLO dashboards |
| 3 | RAG & Knowledge Pipeline | pgvector hybrid search + n8n ingestion |
| 4 | Agent Runtime & MCP | OpenClaw → LiteLLM, sandbox, token budgets |
| 5 | Evals & Guardrails | Promptfoo regression gate |
| 6 | Productize, K8s & Chaos | Kustomize deploy + failover AAR |

See the [Roadmap](roadmap/index.md).

## Quickstart

```bash
# 1) Prepare env
cp compose/.env.example compose/.env
# Edit secrets in compose/.env

# 2) (Host) run Ollama / MLX — example:
# ollama serve && ollama pull llama3.2:3b && ollama pull nomic-embed-text

# 3) Start the lab stack
make up

# 4) MkDocs
make docs-serve   # http://127.0.0.1:8000

# 5) Validate configuration
make validate
```

| Service | Default URL |
|---------|-------------|
| LiteLLM Proxy | http://localhost:4000 |
| Langfuse | http://localhost:3000 |
| n8n | http://localhost:5678 |
| Prometheus | http://localhost:9090 |
| Grafana | http://localhost:3001 |
| PostgreSQL | localhost:5432 |

## Pausing the lab (free host resources)

When you are not using the lab, suspend its components to free CPU and RAM on your MacBook:

```bash
make suspend                 # alias: make stop
make suspend STOP_ORBSTACK=0 # keep OrbStack running (e.g. other containers in use)
make suspend STOP_OLLAMA=0   # keep the Ollama server running
make resume                  # bring everything back
```

- `make suspend` / `make stop` stops the Docker Compose lab stack (`docker compose down`, volumes kept), unloads any Ollama models from RAM and stops the Ollama server, then stops OrbStack (macOS). It is idempotent and never deletes Docker volumes, `compose/.env`, or downloaded Ollama models.
- `make resume` starts OrbStack (if installed and Docker is not reachable), starts Ollama (if installed and its API is not reachable), then runs `make up` and shows `make ps`.
- `make down` only stops the Compose stack; use `make down-volumes` only when you intentionally want to delete the lab's persistent data.

### Demo videos

Both recordings below come from real runs on the MacBook, with English narration and burned-in subtitles.

**`make suspend`**: checks the running lab, suspends the Compose stack, Ollama and OrbStack, then confirms volumes, `compose/.env` and Ollama models are preserved.

<figure markdown="span">
<video controls playsinline preload="metadata" width="100%" style="max-width: 820px; border-radius: 8px;"><source src="assets/videos/make-suspend-demo.mp4" type="video/mp4">Your browser does not support the video tag. <a href="assets/videos/make-suspend-demo.mp4">Download the make suspend demo</a>.</video>
<figcaption><code>make suspend</code> demo (about 35 seconds)</figcaption>
</figure>

**`make resume`**: checks the suspended lab, brings back OrbStack, Ollama and the Compose stack, then confirms the services are up again.

<figure markdown="span">
<video controls playsinline preload="metadata" width="100%" style="max-width: 820px; border-radius: 8px;"><source src="assets/videos/make-resume-demo.mp4" type="video/mp4">Your browser does not support the video tag. <a href="assets/videos/make-resume-demo.mp4">Download the make resume demo</a>.</video>
<figcaption><code>make resume</code> demo (about 30 seconds)</figcaption>
</figure>

## Sync to GitHub

This repo uses **100% standard Git** (no proprietary lock-in). When you are ready to mirror to GitHub (`hungtran84`) and enable GitHub Pages for MkDocs, follow the [sync guide](guides/github-sync.md).

## Repository layout

```text
compose/     Docker Compose lab stack
k8s/         Kustomize (base + overlays/it-lab)
docs/        MkDocs Material (English)
notebooks/   TTFT benchmark & hybrid RAG
evals/       Promptfoo starter suite
.github/     GitHub Actions for Pages (after sync)
```
