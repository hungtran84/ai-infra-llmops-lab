# Runbook — SLO & Incident (LLM Gateway / Serving)

Practical runbook for the local lab and the IT Lab cluster. Target numbers are **starting points** — tune them from week 1–2 benchmarks.

## SLO table

| SLO | Metric / how to measure | Target | Window | Severity on breach |
|-----|-------------------------|--------|--------|--------------------|
| Availability | `(1 - 5xx/total)` from LiteLLM metrics / logs | ≥ 99% | 7-day rolling | Sev-2 |
| p95 TTFT | Client notebook / Langfuse time-to-first-token | < 2.5s (`fast`, warm, local) | 1 hour | Sev-2 |
| p95 total latency | End-to-end completion (fixed `max_tokens`) | < 15s (short prompt) | 1 hour | Sev-3 |
| Error rate | 5xx + client timeout | < 1% | 1 hour | Sev-2 |
| Fallback rate | Requests served by `cloud-fallback` / total | < 5% when local is healthy | 1 hour | Sev-3 (Sev-2 if cost also spikes) |
| Cost | Langfuse / LiteLLM spend per virtual key | ≤ daily budget | 1 day | Sev-3 |

## Alert rules (suggested)

Map these to PrometheusRule / Grafana alerts once metric names match your LiteLLM version:

| Alert | Condition (logic) | For | Action |
|-------|-------------------|-----|--------|
| `LiteLLMHighErrorRate` | error_ratio > 1% | 10m | Page Sev-2 — see § Incident |
| `LiteLLMTTFTDegraded` | p95 TTFT > 2.5s | 15m | Sev-2 — check model load / RAM |
| `LiteLLMFallbackSpike` | fallback_rate > 5% | 10m | Sev-3 — check Ollama/MLX health |
| `LiteLLMCostBurn` | spend > 80% daily budget | 5m | Sev-3 — throttle virtual keys |
| `LiteLLMTargetDown` | scrape UP == 0 | 5m | Sev-2 — pod/service |

> The Compose lab does not ship a `PrometheusRule` CRD; define the logic here, then port it to kube-prometheus on the IT Lab.

## Quick health checks

```bash
# Gateway liveness
curl -sf http://127.0.0.1:4000/health/liveliness

# Model path via gateway
curl -sf http://127.0.0.1:4000/v1/models \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" | head

# Host Ollama
curl -sf http://127.0.0.1:11434/api/tags | head

# Redis
docker compose -f compose/docker-compose.yml exec redis redis-cli -a "$REDIS_PASSWORD" ping
```

## Incident: High error rate / gateway down

1. **Declare** — record start time, severity, and channel.
2. **Mitigate**
   - Port-forward / restart LiteLLM: `docker compose restart litellm` or `kubectl rollout restart deploy/litellm -n ai-lab`
   - If the local model is down: confirm the cloud fallback key is valid; temporarily increase fallback weight
   - If Redis is down: the Proxy can still serve traffic without cache — restore Redis next
3. **Verify** — error rate drops; TTFT returns to baseline; Langfuse shows successful traces.
4. **Rollback change** — if you just promoted a model/prompt: revert the alias to the last eval-passing version.
5. **AAR** within 24–48h.

## Incident: Fallback spike / cost burn

1. Check the host model (Ollama process, Metal memory pressure, thermal throttling).
2. Reduce agent concurrency / disable the reasoning model.
3. Lower `max_tokens`, enable cache, tighten virtual-key budgets.
4. If cloud fallback is mandatory: announce the cost impact.

## Failover drill checklist

- [ ] Backup: record baseline p95 TTFT + error rate for 30 minutes before the drill
- [ ] Inject: stop the primary model **or** `kubectl delete pod` on the gateway
- [ ] Detect: did an alert fire within the SLO window?
- [ ] Recover: start the model / wait for reschedule
- [ ] AAR: detection gaps, runbook gaps, config changes

## Contacts / ownership (fill in)

| Role | Person / team |
|------|---------------|
| Lab owner | |
| Cluster IT Lab | |
| Cloud API billing | |
