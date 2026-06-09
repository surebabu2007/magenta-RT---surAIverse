#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$HOME/Applications/MRT2 - Jam.app"
PORT=7860

has_metal_compiler() {
  if xcrun --find metal >/dev/null 2>&1; then
    return 0
  fi
  if [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
    xcrun --find metal >/dev/null 2>&1
  else
    return 1
  fi
}

ensure_xcode_dev_dir() {
  if [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  fi
}

ensure_metal_toolchain() {
  ensure_xcode_dev_dir
  if ! xcrun --find metal >/dev/null 2>&1; then
    return 1
  fi
  if ! xcrun metal --version >/dev/null 2>&1; then
    echo "Downloading Xcode Metal Toolchain (one-time, ~688 MB)..."
    xcodebuild -downloadComponent MetalToolchain
  fi
}

# First build may run before Metal Toolchain is installed, baking xcrun errors
# into MLX JIT preamble .cpp files and crashing at runtime when loading models.
fix_corrupted_mlx_jit() {
  local jit_dir="$ROOT/build/_deps/mlx-build/mlx/backend/metal/jit"
  local marker='#line 1 ""metal","'
  if [[ -f "$jit_dir/utils.cpp" ]] && grep -qF "$marker" "$jit_dir/utils.cpp" 2>/dev/null; then
    echo "Removing corrupted MLX JIT preambles (Metal compiler was missing during first build)..."
    rm -rf "$jit_dir"
  fi
}

free_gradio_port() {
  local pids
  pids="$(lsof -ti "tcp:${PORT}" -sTCP:LISTEN 2>/dev/null || true)"
  if [[ -z "${pids}" ]]; then
    return 0
  fi
  echo "Stopping old Gradio server on port ${PORT} (PID(s): ${pids})..."
  kill ${pids} 2>/dev/null || true
  sleep 0.5
  pids="$(lsof -ti "tcp:${PORT}" -sTCP:LISTEN 2>/dev/null || true)"
  if [[ -n "${pids}" ]]; then
    kill -9 ${pids} 2>/dev/null || true
  fi
}

build_jam() {
  cd "$ROOT"
  ensure_xcode_dev_dir
  if [[ ! -d .venv ]]; then
    echo "Virtual environment missing. Run the magenta-rt install first."
    exit 1
  fi
  source .venv/bin/activate

  ensure_xcode_dev_dir
  ensure_metal_toolchain

  if ! has_metal_compiler; then
    cat <<'EOF'

Cannot build Jam: Metal compiler not found.

If Xcode is installed, point the developer tools at it (one-time, needs password):
  sudo xcode-select -s /Applications/Xcode.app/Contents/Developer

Then run: ./run_jam.sh build

OR download the pre-built Jam app:
  https://magenta.withgoogle.com/mrt2

EOF
    exit 1
  fi

  if ! command -v node >/dev/null; then
    echo "Node.js required. Install with: brew install node"
    exit 1
  fi

  if ! python -c "import cmake" 2>/dev/null; then
    echo "Installing cmake..."
    uv pip install "cmake<3.28" --python .venv/bin/python
  fi

  if [[ ! -d examples/node_modules ]]; then
    echo "Installing UI dependencies (npm)..."
    (cd examples && npm install)
  fi

  fix_corrupted_mlx_jit

  echo "Building MRT2 - Jam (first build may take 15–30 minutes)..."
  if [[ ! -f build/CMakeCache.txt ]]; then
    cmake . -B build
  fi
  cmake --build build --target deploy_mrt2_jam -j"$(sysctl -n hw.ncpu 2>/dev/null || echo 4)"
}

launch_jam() {
  if [[ ! -d "$APP" ]]; then
    build_jam
  fi
  free_gradio_port
  echo "Launching MRT2 - Jam (real-time MIDI + keyboard, like the HF Jam space)..."
  open "$APP"
}

case "${1:-launch}" in
  build)
    build_jam
    ;;
  launch|"")
    launch_jam
    ;;
  *)
    echo "Usage: $0 [launch|build]"
    exit 1
    ;;
esac
