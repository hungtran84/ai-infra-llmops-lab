#!/usr/bin/env bash
# Suspend / resume the local AI lab to free host resources (CPU / RAM).
#
#   scripts/lab-power.sh suspend   # make suspend / make stop
#   scripts/lab-power.sh resume    # make resume
#
# suspend stops, in order: the Docker Compose lab stack (volumes kept),
# loaded Ollama models + the Ollama server, and OrbStack (macOS).
# It never deletes Docker volumes, compose/.env, or downloaded Ollama models.
# resume reverses it: start OrbStack, start Ollama, then `make up` + `make ps`.
#
# Options (environment variables):
#   STOP_ORBSTACK=0   keep OrbStack running during suspend (default: 1)
#   STOP_OLLAMA=0     keep the Ollama server running during suspend (default: 1);
#                     loaded models are still unloaded from RAM
#   WAIT_SECONDS=60   max seconds to wait for Docker / Ollama on resume
#
# Safe to run repeatedly (idempotent) on macOS and Linux. Never touches
# unrelated processes such as caffeinate.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

COMPOSE_FILE="compose/docker-compose.yml"
COMPOSE_ENV="compose/.env"
OLLAMA_URL="http://127.0.0.1:11434"
STOP_ORBSTACK="${STOP_ORBSTACK:-1}"
STOP_OLLAMA="${STOP_OLLAMA:-1}"
WAIT_SECONDS="${WAIT_SECONDS:-60}"
OS="$(uname -s)"

SUMMARY=()
note() { SUMMARY+=("$1"); echo "  - $1"; }
info() { echo "==> $*"; }
have() { command -v "$1" >/dev/null 2>&1; }

docker_ready() { have docker && docker info >/dev/null 2>&1; }
ollama_ready() { curl -fsS -m 3 -o /dev/null "$OLLAMA_URL/api/tags" 2>/dev/null; }

compose() {
  if [ -f "$COMPOSE_ENV" ]; then
    docker compose -f "$COMPOSE_FILE" --env-file "$COMPOSE_ENV" "$@"
  else
    docker compose -f "$COMPOSE_FILE" "$@"
  fi
}

print_summary() {
  echo
  echo "Summary:"
  local s
  for s in "${SUMMARY[@]}"; do echo "  - $s"; done
}

# ---------------------------------------------------------------- suspend ---
stop_compose() {
  info "Docker Compose lab stack"
  if ! have docker; then
    note "Compose: docker CLI not found, skipped"
    return 0
  fi
  if ! docker_ready; then
    note "Compose: Docker engine not reachable (already stopped?), skipped"
    return 0
  fi
  if compose down; then
    note "Compose: lab stack stopped (volumes kept)"
  else
    note "Compose: 'docker compose down' reported an error (see above)"
  fi
}

unload_ollama_models() {
  have ollama || return 0
  ollama_ready || return 0
  local models m
  models="$(ollama ps 2>/dev/null | awk 'NR > 1 && NF {print $1}')"
  if [ -z "$models" ]; then
    note "Ollama: no models loaded in RAM"
    return 0
  fi
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    if ollama stop "$m" >/dev/null 2>&1; then
      note "Ollama: unloaded model '$m' from RAM"
    else
      note "Ollama: could not unload model '$m'"
    fi
  done <<<"$models"
}

ollama_server_running() {
  ollama_ready && return 0
  pgrep -f 'ollama serve' >/dev/null 2>&1 && return 0
  if [ "$OS" = "Darwin" ] && pgrep -x Ollama >/dev/null 2>&1; then
    return 0
  fi
  return 1
}

stop_ollama() {
  info "Ollama"
  if ! have ollama && ! { [ "$OS" = "Darwin" ] && [ -d /Applications/Ollama.app ]; }; then
    note "Ollama: not installed, skipped"
    return 0
  fi

  unload_ollama_models

  if [ "$STOP_OLLAMA" = "0" ]; then
    note "Ollama: server left running (STOP_OLLAMA=0)"
    return 0
  fi
  if ! ollama_server_running; then
    note "Ollama: server not running"
    return 0
  fi

  local i
  # 1) Homebrew service (macOS / Linux)
  if have brew && brew services list 2>/dev/null | awk '$1 == "ollama" && $2 ~ /^(started|scheduled)$/ {f=1} END {exit !f}'; then
    brew services stop ollama >/dev/null 2>&1 && note "Ollama: stopped Homebrew service"
  fi

  # 2) systemd service (Linux)
  if [ "$OS" = "Linux" ] && have systemctl && systemctl is-active --quiet ollama 2>/dev/null; then
    if systemctl stop ollama >/dev/null 2>&1 || sudo -n systemctl stop ollama >/dev/null 2>&1; then
      note "Ollama: stopped systemd service"
    fi
  fi

  # 3) Ollama.app (macOS menu bar app)
  if [ "$OS" = "Darwin" ] && pgrep -x Ollama >/dev/null 2>&1; then
    osascript -e 'quit app "Ollama"' >/dev/null 2>&1 || true
    for i in $(seq 1 10); do
      pgrep -x Ollama >/dev/null 2>&1 || break
      sleep 1
    done
    # AppleScript quit can be refused (e.g. "User canceled" / no Automation
    # permission); fall back to SIGTERM on the menu bar app itself, otherwise
    # the app just relaunches the server that step 4 stops.
    if pgrep -x Ollama >/dev/null 2>&1; then
      pkill -TERM -x Ollama >/dev/null 2>&1 || true
      for i in $(seq 1 10); do
        pgrep -x Ollama >/dev/null 2>&1 || break
        sleep 1
      done
    fi
    if pgrep -x Ollama >/dev/null 2>&1; then
      note "Ollama: could not quit Ollama.app"
    else
      note "Ollama: quit Ollama.app"
    fi
  fi

  # 4) Standalone background 'ollama serve'
  if pgrep -f 'ollama serve' >/dev/null 2>&1; then
    pkill -TERM -f 'ollama serve' >/dev/null 2>&1 || true
    for i in $(seq 1 10); do
      pgrep -f 'ollama serve' >/dev/null 2>&1 || break
      sleep 1
    done
  fi

  if ollama_server_running; then
    note "Ollama: server still running (could not stop it automatically)"
  else
    note "Ollama: server stopped (downloaded models kept)"
  fi
}

orbstack_running() {
  [ "$OS" = "Darwin" ] || return 1
  pgrep -x OrbStack >/dev/null 2>&1 && return 0
  docker_ready && return 0
  return 1
}

stop_orbstack() {
  info "OrbStack"
  if [ "$OS" != "Darwin" ] || ! have orb; then
    note "OrbStack: not installed (or not macOS), skipped"
    return 0
  fi
  if [ "$STOP_ORBSTACK" = "0" ]; then
    note "OrbStack: left running (STOP_ORBSTACK=0)"
    return 0
  fi
  if ! orbstack_running; then
    note "OrbStack: not running"
    return 0
  fi
  if orb stop >/dev/null 2>&1; then
    note "OrbStack: stopped"
  else
    note "OrbStack: 'orb stop' reported an error"
  fi
}

suspend() {
  echo "Suspending AI lab (volumes, compose/.env and Ollama models are preserved)"
  stop_compose
  stop_ollama
  stop_orbstack
  print_summary
  echo
  echo "Preserved: Docker volumes, compose/.env, downloaded Ollama models."
  echo "Bring everything back with: make resume"
}

# ----------------------------------------------------------------- resume ---
wait_for() {
  local what="$1" fn="$2" i=0
  while [ "$i" -lt "$WAIT_SECONDS" ]; do
    "$fn" && return 0
    sleep 2
    i=$((i + 2))
  done
  echo "  WARN $what did not become ready within ${WAIT_SECONDS}s"
  return 1
}

start_orbstack() {
  info "OrbStack / Docker"
  if docker_ready; then
    note "Docker: engine already reachable"
    return 0
  fi
  if [ "$OS" = "Darwin" ] && have orb; then
    orb start >/dev/null 2>&1 || open -a OrbStack >/dev/null 2>&1 || true
    note "OrbStack: start requested"
  elif [ "$OS" = "Darwin" ] && [ -d /Applications/OrbStack.app ]; then
    open -a OrbStack >/dev/null 2>&1 || true
    note "OrbStack: start requested"
  elif [ "$OS" = "Darwin" ] && [ -d /Applications/Docker.app ]; then
    open -a Docker >/dev/null 2>&1 || true
    note "Docker Desktop: start requested"
  fi
  if wait_for "Docker engine" docker_ready; then
    note "Docker: engine reachable"
    return 0
  fi
  note "Docker: engine not reachable"
  return 1
}

start_ollama() {
  info "Ollama"
  if ollama_ready; then
    note "Ollama: API already reachable"
    return 0
  fi
  if ! have ollama && ! { [ "$OS" = "Darwin" ] && [ -d /Applications/Ollama.app ]; }; then
    note "Ollama: not installed, skipped"
    return 0
  fi

  local started=""
  if have brew && brew list --formula ollama >/dev/null 2>&1; then
    brew services start ollama >/dev/null 2>&1 && started="Homebrew service"
  fi
  if [ -z "$started" ] && [ "$OS" = "Linux" ] && have systemctl \
    && systemctl list-unit-files ollama.service 2>/dev/null | grep -q ollama; then
    if systemctl start ollama >/dev/null 2>&1 || sudo -n systemctl start ollama >/dev/null 2>&1; then
      started="systemd service"
    fi
  fi
  if [ -z "$started" ] && [ "$OS" = "Darwin" ] && [ -d /Applications/Ollama.app ]; then
    open -g -a Ollama >/dev/null 2>&1 && started="Ollama.app"
  fi
  if [ -z "$started" ] && have ollama; then
    mkdir -p tmp
    nohup ollama serve >tmp/ollama-serve.log 2>&1 &
    started="background 'ollama serve' (log: tmp/ollama-serve.log)"
  fi
  note "Ollama: start requested via ${started:-unknown method}"

  if wait_for "Ollama API" ollama_ready; then
    note "Ollama: API reachable at $OLLAMA_URL"
  else
    note "Ollama: API not reachable yet"
  fi
}

resume() {
  echo "Resuming AI lab"
  local rc=0
  start_orbstack || rc=1
  start_ollama

  info "Docker Compose lab stack"
  if [ "$rc" -ne 0 ] || ! docker_ready; then
    note "Compose: Docker engine not reachable; stack not started"
    print_summary
    return 1
  fi
  if make up; then
    note "Compose: lab stack started (make up)"
  else
    note "Compose: 'make up' failed"
    rc=1
  fi
  print_summary
  echo
  make ps || true
  return "$rc"
}

case "${1:-}" in
  suspend|stop) suspend ;;
  resume|start) resume ;;
  *)
    echo "Usage: $0 {suspend|resume}" >&2
    exit 2
    ;;
esac
