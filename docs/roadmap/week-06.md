# Week 6 — Packaging as a Product, K8s & Chaos

**Goal:** Package **stateless** components onto IT Lab Kubernetes (Kustomize), run chaos/failover drills, and finish the architecture doc + AAR/runbook.

## Learning content

### Product boundary

“Production-grade” lab does **not** mean everything must run on K8s on day one:

| Put on the cluster | Keep outside / deliberate |
|--------------------|---------------------------|
| LiteLLM Proxy | Weights on a dedicated GPU/Mac node |
| Redis (cache) | Postgres with a backup policy |
| n8n | Secrets via sealed/external secrets |
| ServiceMonitor, KEDA, HTTPRoute | — |

Manifests: `k8s/base` + `k8s/overlays/it-lab`.

### Chaos / failover drills

Minimum scenarios:

1. **Kill primary model** — stop the Ollama `fast` model or block network to the model server → observe fallback + fallback-rate SLO.
2. **Burst traffic** — parallel N requests → watch queueing, p95 TTFT, KEDA scale (if enabled).
3. **Proxy pod kill** — `kubectl delete pod -l app.kubernetes.io/name=litellm` → downtime vs readiness.

### AAR (After Action Review)

After each drill capture:

- Timeline
- Impact (which SLOs breached)
- Detection (which alerts fired / missed)
- Corrective actions (timeouts, replicas, cache TTL, model size)

## Lab steps

1. `kubectl kustomize k8s/overlays/it-lab | less` — review.
2. Replace Secret placeholders; apply the overlay to namespace `ai-lab` (IT Lab cluster).
3. Point HTTPRoute / port-forward at LiteLLM; re-run Promptfoo.
4. Execute at least two drills above; collect Grafana + Langfuse evidence.
5. Update the [runbook](../runbooks/slo-and-incident.md) with real lab numbers.
6. (Optional) Sync the repo to GitHub + Pages — [github-sync](../guides/github-sync.md).

## Completion criteria

- [ ] `kubectl apply -k k8s/overlays/it-lab` succeeds (or intentional dry-run if CRDs are missing)
- [ ] At least one failover drill has a timeline + AAR
- [ ] Architecture overview matches the real runtime
- [ ] Eval gate still passes against the K8s endpoint

## Full-lab Definition of Done

Return to the checklist in the [Roadmap index](index.md) — mark completion and store the benchmark baseline.
