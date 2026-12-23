# Week 4 — Agent Runtime with OpenClaw & MCP

**Goal:** Agents call models through LiteLLM Proxy; tools go through MCP with least privilege, human-in-the-loop, and token budgets.

## Learning content

### Why everything goes through the Gateway

- One place to enforce model allow-lists, fallback, cache, tracing, and budgets.
- Backend model swaps do not require agent code changes — only alias / router updates.

### MCP (Model Context Protocol)

| Tool | Safety boundary |
|------|-----------------|
| Filesystem | Sandbox workspace only |
| Postgres | Read-only DSN / views |
| Shell / kubectl | Command allow-list; deny apply/delete by default |
| Webhook / chat | HITL required |

### Human-in-the-loop (HITL)

- Require confirmation before: writing outside the sandbox, opening PRs, deploying, sending messages.
- Log approve/deny decisions for AAR.

### Token & cost budgets

Create a **dedicated virtual key** for OpenClaw (`max_budget`, model allow-list). Never inject the master key into the agent.

Detailed setup: see `compose/openclaw/README.md` in the repo (outside the MkDocs site).

## Lab steps

1. Generate a virtual key (see the OpenClaw README).
2. Configure OpenClaw with `base_url=http://127.0.0.1:4000/v1`.
3. Attach a scoped filesystem MCP tool + (optional) RAG lookup tool.
4. Run one task: “Summarize the SLO runbook and propose alerts” — read-only over docs.
5. Attempt to exceed budget / call a disallowed model → must fail closed.
6. Confirm Langfuse traces carry `metadata.owner=openclaw`.

## Completion criteria

- [ ] Agent uses only a virtual key
- [ ] Tools lack cluster-admin / arbitrary-write privileges
- [ ] At least one HITL step exists in a sensitive flow
- [ ] Token budget blocks over-limit requests (or the test method is documented)

## Short threat model

An agent is an untrusted executor. Treat every tool output as **untrusted data** (including prompt injection via RAG documents). Week 5 guardrails add another control layer.
