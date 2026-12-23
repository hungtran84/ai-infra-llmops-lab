#!/usr/bin/env bash
# Validate YAML configs, notebooks, and MkDocs build for this lab repo.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail=0
pass() { echo "  OK  $*"; }
warn() { echo "  WARN $*"; }
die()  { echo "  FAIL $*"; fail=1; }

echo "==> Python / PyYAML"
python3 - <<'PY'
import importlib.util
import sys
if importlib.util.find_spec("yaml") is None:
    import subprocess
    subprocess.check_call([sys.executable, "-m", "pip", "install", "-q", "PyYAML"])
print("PyYAML ready")
PY

echo "==> YAML syntax"
python3 - <<'PY'
import sys
from pathlib import Path
import yaml

class GentleLoader(yaml.SafeLoader):
    """Allow MkDocs !!python/name tags without executing them."""


def _ignore_python_name(loader, suffix, node):  # noqa: ARG001
    return getattr(node, "value", None)


GentleLoader.add_multi_constructor("tag:yaml.org,2002:python/name", _ignore_python_name)

roots = [
    Path("compose"),
    Path("k8s"),
    Path("evals"),
    Path(".github"),
]
files = [Path("mkdocs.yml")]
for root in roots:
    if root.exists():
        files.extend(sorted(root.rglob("*.yml")))
        files.extend(sorted(root.rglob("*.yaml")))

errors = 0
for path in files:
    try:
        text = path.read_text(encoding="utf-8")
        list(yaml.load_all(text, Loader=GentleLoader))
        print(f"  OK  {path}")
    except Exception as exc:  # noqa: BLE001
        errors += 1
        print(f"  FAIL {path}: {exc}", file=sys.stderr)

litellm = Path("compose/litellm/config.yaml")
if litellm.exists():
    data = yaml.load(litellm.read_text(encoding="utf-8"), Loader=GentleLoader)
    assert isinstance(data, dict), "LiteLLM config must be a mapping"
    assert "model_list" in data, "LiteLLM config missing model_list"

sys.exit(1 if errors else 0)
PY

echo "==> Docker Compose config"
if command -v docker >/dev/null 2>&1; then
  if [ ! -f compose/.env ]; then
    cp compose/.env.example compose/.env
  fi
  if docker compose -f compose/docker-compose.yml --env-file compose/.env config -q; then
    pass "docker compose config"
  else
    die "docker compose config"
  fi
else
  warn "docker not installed; skipped compose config"
fi

echo "==> Jupyter notebooks (nbformat JSON)"
python3 - <<'PY'
import json
import sys
from pathlib import Path

required_keys = {"nbformat", "nbformat_minor", "metadata", "cells"}
errors = 0
for path in sorted(Path("notebooks").glob("*.ipynb")):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        missing = required_keys - set(data)
        if missing:
            raise ValueError(f"missing keys: {sorted(missing)}")
        if not isinstance(data["cells"], list) or not data["cells"]:
            raise ValueError("cells must be a non-empty list")
        if data["nbformat"] < 4:
            raise ValueError(f"nbformat {data['nbformat']} < 4")
        print(f"  OK  {path} ({len(data['cells'])} cells)")
    except Exception as exc:  # noqa: BLE001
        errors += 1
        print(f"  FAIL {path}: {exc}", file=sys.stderr)
sys.exit(1 if errors else 0)
PY

echo "==> Required files present"
required=(
  README.md
  Makefile
  mkdocs.yml
  requirements-docs.txt
  compose/docker-compose.yml
  compose/.env.example
  compose/litellm/config.yaml
  compose/prometheus/prometheus.yml
  compose/grafana/provisioning/datasources/prometheus.yml
  compose/openclaw/README.md
  k8s/base/kustomization.yaml
  k8s/overlays/it-lab/kustomization.yaml
  notebooks/01_llm_benchmark_ttft.ipynb
  notebooks/02_pgvector_hybrid_rag.ipynb
  notebooks/requirements.txt
  evals/promptfooconfig.yaml
  evals/README.md
  .github/workflows/docs.yml
  docs/index.md
  docs/architecture/overview.md
  docs/roadmap/index.md
  docs/roadmap/week-01.md
  docs/roadmap/week-02.md
  docs/roadmap/week-03.md
  docs/roadmap/week-04.md
  docs/roadmap/week-05.md
  docs/roadmap/week-06.md
  docs/runbooks/slo-and-incident.md
  docs/guides/github-sync.md
)
for f in "${required[@]}"; do
  if [ -f "$f" ]; then
    pass "$f"
  else
    die "missing $f"
  fi
done

echo "==> MkDocs build --strict"
python3 -m venv .venv-docs-ci
# shellcheck disable=SC1091
source .venv-docs-ci/bin/activate
pip install -q -r requirements-docs.txt
if mkdocs build --strict; then
  pass "mkdocs build --strict"
else
  die "mkdocs build --strict"
fi
deactivate
rm -rf .venv-docs-ci site

if [ "$fail" -ne 0 ]; then
  echo "Validation FAILED"
  exit 1
fi
echo "Validation PASSED"
