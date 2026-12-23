# Week 3 — RAG & Knowledge Pipeline

**Goal:** Document → chunk → embedding → PostgreSQL/`pgvector` → hybrid search, with n8n automating ingest.

## Learning content

### Chunking & embeddings

- Chunk size / overlap affect recall and context-window usage.
- Lab embedding model: alias `embedding` (e.g. `nomic-embed-text`) via LiteLLM.
- Persist metadata (source, title, ingested_at) for auditability.

### Hybrid search

1. **Full-text** (`tsvector` / `ts_rank`) — strong for exact keywords.
2. **Vector cosine** — strong for paraphrase / semantic match.
3. **Combined** (RRF or weighted score) — recommended default for internal SRE docs.

Bootstrap schema: `compose/postgres/init.sql` (schema `knowledge`).

### n8n automation

Sample flow:

```text
Schedule / Webhook / Watch folder
  → Extract text
  → Split chunks
  → HTTP Request → LiteLLM /v1/embeddings (model: embedding)
  → Postgres upsert (documents + chunks)
```

n8n UI: http://localhost:5678 (basic auth from `.env`).

## Lab steps

1. `make up` — wait for postgres healthy.
2. Install notebook deps: `make notebooks-install`
3. Run `notebooks/02_pgvector_hybrid_rag.ipynb`:
   - Ingest a few sample documents (runbook / architecture markdown)
   - Embed via the Proxy
   - Query with hybrid search
4. In n8n, create a minimal ingest workflow (even one manual document counts).
5. Measure retrieval latency separately from generation latency.

## Completion criteria

- [ ] `knowledge.documents` / `knowledge.chunks` contain real data
- [ ] Hybrid queries return relevant chunks for ≥ 3 questions
- [ ] n8n workflow succeeds at least once
- [ ] Embeddings always go through LiteLLM (visible in Langfuse traces)

## SRE notes

RAG failures often come from **stale data** and **silent embedding drift** (changing the embed model without re-indexing). Treat re-embed as a migration.
