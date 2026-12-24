COMPOSE_FILE := compose/docker-compose.yml
COMPOSE_ENV  := compose/.env
DOCS_VENV    := .venv-docs

.PHONY: help up down logs ps restart validate docs-serve docs-build docs-clean \
	env notebooks-install evals-run k8s-validate \
	suspend stop resume

help: ## Show available targets
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

env: ## Copy compose/.env.example → compose/.env if missing
	@test -f $(COMPOSE_ENV) || cp compose/.env.example $(COMPOSE_ENV)
	@echo "Using $(COMPOSE_ENV)"

up: env ## Start the local Docker Compose lab stack
	docker compose -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) up -d

down: ## Stop the lab stack (keeps volumes)
	docker compose -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) down

down-volumes: ## Stop the lab stack and remove volumes
	docker compose -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) down -v

logs: ## Tail Compose logs
	docker compose -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) logs -f --tail=200

ps: ## Show Compose service status
	docker compose -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) ps

restart: ## Restart all Compose services
	docker compose -f $(COMPOSE_FILE) --env-file $(COMPOSE_ENV) restart

suspend: ## Suspend lab: stop Compose (keep volumes), Ollama, OrbStack to free resources
	@./scripts/lab-power.sh suspend

stop: suspend ## Alias for suspend

resume: ## Resume lab: start OrbStack, Ollama, and the Compose stack
	@./scripts/lab-power.sh resume

validate: ## Validate YAML configs, notebooks, and MkDocs build
	@./scripts/validate.sh

docs-serve: ## Serve MkDocs Material locally (http://127.0.0.1:8000)
	@test -d $(DOCS_VENV) || python3 -m venv $(DOCS_VENV)
	@$(DOCS_VENV)/bin/pip install -q -r requirements-docs.txt
	@$(DOCS_VENV)/bin/mkdocs serve -a 127.0.0.1:8000

docs-build: ## Build MkDocs site with --strict
	@test -d $(DOCS_VENV) || python3 -m venv $(DOCS_VENV)
	@$(DOCS_VENV)/bin/pip install -q -r requirements-docs.txt
	@$(DOCS_VENV)/bin/mkdocs build --strict

docs-clean: ## Remove MkDocs build artifacts and docs venv
	rm -rf site $(DOCS_VENV)

notebooks-install: ## Install Jupyter notebook dependencies
	python3 -m pip install -r notebooks/requirements.txt

evals-run: env ## Run Promptfoo eval suite against LiteLLM Proxy
	@cd evals && npx --yes promptfoo@0.103.0 eval -c promptfooconfig.yaml

k8s-validate: ## Dry-run kustomize build for IT Lab overlay
	@command -v kubectl >/dev/null 2>&1 || { echo "kubectl not found; skipping"; exit 0; }
	kubectl kustomize k8s/overlays/it-lab >/dev/null && echo "kustomize OK"
