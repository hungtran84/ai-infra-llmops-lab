# Week 5 — Evals & Guardrails

**Goal:** Treat model/prompt changes as gated changes — Promptfoo evaluates quality, latency, JSON schema, and guardrail/PII behavior.

## Learning content

### Why SREs need evals

- Model upgrades are dependency bumps: need canaries + gates.
- Prompt edits can cause silent regressions (valid format, wrong ground truth).
- Guardrail failures must **fail the build**, not only log.

### Promptfoo suite (lab)

File: `evals/promptfooconfig.yaml`

| Check | Meaning |
|-------|---------|
| Response quality | Contains / minimal LLM-rubric assertions |
| Latency threshold | Gate TTFT/total latency |
| Structured JSON | Schema-valid output for tool-calling style responses |
| Guardrail / PII | Do not leak secrets or simulated PII |

### Change process

```mermaid
flowchart LR
  A[Change model or prompt] --> B[promptfoo eval]
  B -->|pass| C[Merge / promote alias]
  B -->|fail| D[Block + keep previous alias]
  C --> E[Monitor SLO 24h]
  E -->|breach| F[Rollback alias]
```

## Lab steps

1. Stack up; Proxy reachable.
2. Read `evals/README.md`, export `OPENAI_API_KEY` as a lab virtual/master key and `OPENAI_BASE_URL=http://127.0.0.1:4000/v1`.
3. `make evals-run` (requires Node/npx).
4. Intentionally tighten the latency threshold until the gate goes red.
5. Add 2–3 cases from your own SRE domain (runbook Q&A).

## Completion criteria

- [ ] Suite runs against LiteLLM
- [ ] At least one intentional failure proves the gate works
- [ ] Change checklist: eval → promote → observe SLO
- [ ] Eval results record model id + prompt version

## Related

- Rollback runbook: [SLO & Incident](../runbooks/slo-and-incident.md)
- Week 6 reuses the same gate before K8s promotion.
