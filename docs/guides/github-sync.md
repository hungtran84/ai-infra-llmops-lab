# Sync the Origin repo to GitHub & enable GitHub Pages

This repository is **plain Git** (no required hooks / LFS / submodules). You can mirror it to GitHub under `hungtran84` and use the bundled workflow to publish MkDocs Material.

## 0. Prerequisites

- Origin repo `hungts/ai-infra-llmops-lab` already has commits on `main` (or a merged branch).
- You have a GitHub account `hungtran84` with permission to create repos.
- Local machine (or CI) has `git` plus GitHub auth (`gh auth login`, SSH key, or HTTPS token).

## 1. Create an empty GitHub repository

```bash
# Example using GitHub CLI
gh repo create hungtran84/ai-infra-llmops-lab \
  --private \
  --description "AI Infra / LLMOps & Agentic AI personal lab" \
  --disable-wiki
```

Or create it manually on github.com — **do not** tick “Add README” (avoids history conflicts).

## 2. Add the remote and push

From your current Origin clone:

```bash
git remote -v
# origin → Origin

git remote add github git@github.com:hungtran84/ai-infra-llmops-lab.git
# or HTTPS:
# git remote add github https://github.com/hungtran84/ai-infra-llmops-lab.git

git fetch origin
git checkout main
git push -u github main
```

Push tags if any exist:

```bash
git push github --tags
```

## 3. Ongoing sync (simple mirror)

### Option A — two remotes, push manually

```bash
git push origin main
git push github main
```

### Option B — remote `all`

```bash
git remote add all https://origin.cursor.com/hungts/ai-infra-llmops-lab.git
# then edit .git/config so remote.all has two push URLs (origin + github)
git push all main
```

### Option C — GitHub Actions mirror from Origin (advanced)

Only needed when Origin remains source of truth and you want auto-push; configure a PAT with `repo` scope in GitHub Secrets. Not required for this lab.

## 4. Enable GitHub Pages (MkDocs Material)

The repo already ships `.github/workflows/docs.yml`.

1. On GitHub: **Settings → Pages → Build and deployment**
2. Source: **GitHub Actions**
3. Push to `main` (or re-run the workflow) — the `deploy` job publishes the artifact to Pages.
4. Default site URL: `https://hungtran84.github.io/ai-infra-llmops-lab/`

This matches `site_url` in `mkdocs.yml`. If you rename the repo, update `site_url` accordingly.

### Workflow permissions

**Settings → Actions → General**: allow Pages / GITHUB_TOKEN read&write if org policy requires it.

## 5. Post-sync checks

```bash
# Clone from GitHub and build docs
git clone git@github.com:hungtran84/ai-infra-llmops-lab.git
cd ai-infra-llmops-lab
make docs-build
make validate
```

## 6. What not to commit

- `compose/.env` (secrets) — only `.env.example`
- Real K8s Secrets (keep template placeholders)
- `site/` (MkDocs output) — already in `.gitignore`
- Virtualenv `.venv*`

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| Pages 404 | Wait for a green workflow; check `site_url` / repo name |
| Workflow permission denied | Enable GITHUB_TOKEN write + Pages source = Actions |
| Histories diverge | `git pull --rebase` per remote; avoid force-pushing shared `main` |
| MkDocs `--strict` fails | Run `make docs-build` locally and fix broken links |
