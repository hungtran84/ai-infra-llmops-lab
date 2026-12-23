# 6-week roadmap

A Senior SRE learning path: each week owns **one architecture layer**, a **hands-on lab**, and **measurable completion criteria**.

## Learning principles

1. **Measure first** — do not pick a model/prompt because it “feels good”; measure TTFT, ITL, errors, and cost.
2. **Gateway-first** — every client goes through LiteLLM Proxy.
3. **Change management** — model/prompt changes are changes: eval gate + rollback.
4. **Least privilege** — agents never hold the master key; tools stay sandboxed.
5. **Write it down** — update the runbook / short AAR every week.

## Schedule

| Week | Doc | Primary lab |
|------|-----|-------------|
| 1 | [Model Serving & AI Gateway](week-01.md) | Ollama/MLX + LiteLLM + Redis + benchmark notebook |
| 2 | [Observability & SRE Metrics](week-02.md) | Langfuse + Prometheus/Grafana + SLO |
| 3 | [RAG & Knowledge Pipeline](week-03.md) | pgvector + n8n + hybrid RAG notebook |
| 4 | [Agent Runtime & MCP](week-04.md) | OpenClaw → Proxy + MCP sandbox |
| 5 | [Evals & Guardrails](week-05.md) | Promptfoo suite + regression gate |
| 6 | [Productize, K8s & Chaos](week-06.md) | Kustomize IT Lab + chaos drill + AAR |

## Definition of Done (full program)

- [ ] `make up` is stable on Mac; healthchecks green
- [ ] TTFT / tokens/sec numbers for at least two models
- [ ] Grafana dashboard + Langfuse traces for happy path and fallback
- [ ] Hybrid RAG answers questions over at least one internal lab corpus
- [ ] Agent calls MCP tools with budget + HITL
- [ ] Promptfoo fails when latency/guardrail thresholds are violated
- [ ] Stateless gateway runs on IT Lab K8s; failover runbook exists
