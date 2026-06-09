#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

PORT=7860

if [[ ! -d .venv ]]; then
  echo "Virtual environment not found. Run the install steps first."
  exit 1
fi

source .venv/bin/activate

# Ensure Gradio never creates a public tunnel, even if GRADIO_SHARE is set.
export GRADIO_SHARE=false

if ! python -c "import gradio" 2>/dev/null; then
  echo "Installing gradio..."
  uv pip install gradio --python .venv/bin/python
fi

free_port() {
  local pids
  pids="$(lsof -ti "tcp:${PORT}" -sTCP:LISTEN 2>/dev/null || true)"
  if [[ -z "${pids}" ]]; then
    return 0
  fi

  echo "Port ${PORT} is in use. Stopping PID(s): ${pids}"
  kill ${pids} 2>/dev/null || true
  sleep 0.5

  pids="$(lsof -ti "tcp:${PORT}" -sTCP:LISTEN 2>/dev/null || true)"
  if [[ -n "${pids}" ]]; then
    echo "Force stopping PID(s): ${pids}"
    kill -9 ${pids} 2>/dev/null || true
    sleep 0.2
  fi
}

free_port

exec python examples/gradio_app.py "$@"
