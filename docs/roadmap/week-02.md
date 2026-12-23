# Week 2 — Observability & SRE Metrics

**Goal:** Observe LLM behavior like a production service — tracing (Langfuse) + metrics (Prometheus/Grafana) + SLOs.

## Learning content

### Langfuse

- Trace each completion: model, latency, token usage, errors.
- Compare spans for local vs cloud fallback paths.
- Attach `user_id` / `session_id` / `metadata` from clients (notebooks, agents).

### Prometheus / Grafana

- LiteLLM exposes `/metrics` (via the `prometheus` callback in config).
- Compose scrapes `litellm:4000` and provisions the Grafana datasource.

### Suggested lab SLOs

| SLO | Starting lab target | Notes |
|-----|---------------------|-------|
| p95 TTFT | < 2.5s (`fast`, local, warm) | Cold starts can be higher — track separately |
| Error rate | < 1% / 1h | 5xx + timeouts |
| Fallback rate | < 5% / 1h when local is healthy | Spikes signal Ollama/Mac overload |
| Token cost | Daily budget per virtual key | Cloud fallback is more expensive — alert on burn |

Alerting detail & runbook: [SLO & Incident](../runbooks/slo-and-incident.md).

## Lab steps

1. Ensure the week-1 stack is healthy; Langfuse UI: http://localhost:3000
2. Create a Langfuse project / API keys → set `LANGFUSE_*` in `compose/.env` → `make restart` (or recreate litellm).
3. Generate traffic from the notebook or a `curl` loop.
4. Grafana http://localhost:3001 — build panels for:
   - Request rate
   - Error ratio
   - Latency histogram (when metrics are available)
5. Draft SLOs into the runbook (copy the table above and tune to your machine).

## Completion criteria

- [ ] Langfuse shows successful requests and fallback traces
- [ ] Prometheus target `litellm` is UP
- [ ] Dashboard has at least three panels
- [ ] Four SLOs are defined with clear measurement methods

## Anti-patterns

- Judging “feels fast” instead of percentiles.
- Alerting only on raw QPS without error/fallback ratios.
- Sharing the master key across every client — you cannot attribute cost per workload.
