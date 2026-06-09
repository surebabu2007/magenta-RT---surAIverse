#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# surAIverse / Magenta RealTime 2 — one-click installer
#
# Usage (fresh Mac):
#   curl -fsSL https://raw.githubusercontent.com/surebabu2007/magenta-RT---surAIverse/main/install.sh | bash
#
# Or locally:
#   chmod +x install.sh && ./install.sh
#
# What this script does:
#   1. Checks prerequisites (macOS 14+, Apple Silicon)
#   2. Installs Homebrew, uv, Node, CMake if missing
#   3. Installs Xcode CLI tools + Xcode if needed for Metal compiler
#   4. Clones this repo (if not already present)
#   5. Sets up Python venv + magenta-rt[mlx]
#   6. Downloads ML model weights (~2.7 GB)
#   7. Tries to download a pre-built app from GitHub Releases;
#      falls back to building from source (~15–30 min first time)
#   8. Copies app to ~/Applications and launches it
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

# ── Config ────────────────────────────────────────────────────────────────────
REPO_URL="https://github.com/surebabu2007/magenta-RT---surAIverse.git"   # ← change after fork
REPO_DIR="$HOME/Documents/surAIverse"
APP_NAME="MRT2 - Jam"
APP_DEST="$HOME/Applications/${APP_NAME}.app"
MODEL_NAME="mrt2_base"
MAGENTA_DIR="$HOME/Documents/Magenta/magenta-rt-v2"

# ── Helpers ───────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'
info()    { echo -e "${CYAN}▶ $*${NC}"; }
success() { echo -e "${GREEN}✓ $*${NC}"; }
warn()    { echo -e "${YELLOW}⚠ $*${NC}"; }
die()     { echo -e "${RED}✗ $*${NC}" >&2; exit 1; }

step() {
    echo ""
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${CYAN} $*${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

# ── 1. Platform check ─────────────────────────────────────────────────────────
step "1/8 · Checking your Mac"

ARCH=$(uname -m)
[[ "$ARCH" == "arm64" ]] || die "surAIverse requires Apple Silicon (M1/M2/M3/M4). This Mac is $ARCH."

SW_VER=$(sw_vers -productVersion)
MAJOR=$(echo "$SW_VER" | cut -d. -f1)
[[ "$MAJOR" -ge 14 ]] || die "macOS 14 (Sonoma) or later required. Found $SW_VER."

success "Apple Silicon · macOS $SW_VER"

# ── 2. Homebrew ───────────────────────────────────────────────────────────────
step "2/8 · Homebrew"

if ! command -v brew &>/dev/null; then
    info "Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    # Add brew to PATH for this session
    eval "$(/opt/homebrew/bin/brew shellenv)" 2>/dev/null || true
else
    success "Homebrew already installed"
fi

# Ensure brew is in PATH
eval "$(/opt/homebrew/bin/brew shellenv)" 2>/dev/null || true

# ── 3. System tools ───────────────────────────────────────────────────────────
step "3/8 · Node.js, CMake, uv"

brew_install() {
    if brew list "$1" &>/dev/null 2>&1; then
        success "$1 already installed"
    else
        info "Installing $1..."
        brew install "$1"
    fi
}

brew_install node
brew_install cmake

# uv (fast Python manager)
if ! command -v uv &>/dev/null; then
    info "Installing uv..."
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$PATH"
    export PATH="$HOME/.cargo/bin:$PATH"
else
    success "uv already installed"
fi
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

# Python 3.12
if ! uv python find 3.12 &>/dev/null 2>&1; then
    info "Installing Python 3.12 via uv..."
    uv python install 3.12
fi
success "Python 3.12 available"

# ── 4. Xcode + Metal Toolchain ────────────────────────────────────────────────
step "4/8 · Xcode + Metal compiler"

ensure_metal_compiler() {
    if [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
        export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
        if xcrun --find metal &>/dev/null 2>&1; then
            success "Xcode Metal compiler ready"
            return 0
        fi
        # Metal toolchain may not be downloaded yet
        warn "Metal compiler missing — downloading Xcode Metal Toolchain (~688 MB)..."
        xcodebuild -downloadComponent MetalToolchain
        if xcrun --find metal &>/dev/null 2>&1; then
            success "Metal compiler ready"
            return 0
        fi
    fi

    # Xcode not installed — try CLI tools first (won't have Metal)
    if ! xcode-select -p &>/dev/null 2>&1; then
        info "Installing Xcode Command Line Tools..."
        xcode-select --install 2>/dev/null || true
        echo ""
        warn "────────────────────────────────────────────────────"
        warn " A dialog opened to install Xcode Command Line Tools."
        warn " Please click Install, wait for it to finish, then"
        warn " run this installer again."
        warn "────────────────────────────────────────────────────"
        exit 0
    fi

    # CLT installed but no Xcode → Metal won't work → need full Xcode
    echo ""
    warn "────────────────────────────────────────────────────────────────"
    warn " Full Xcode is required to compile Metal GPU shaders."
    warn " Please install Xcode from the Mac App Store (free, ~15 GB):"
    warn "   https://apps.apple.com/app/xcode/id497799835"
    warn " Then run this installer again."
    warn "────────────────────────────────────────────────────────────────"
    exit 0
}

ensure_metal_compiler

# ── 5. Clone repo ─────────────────────────────────────────────────────────────
step "5/8 · Getting surAIverse source"

if [[ -d "$REPO_DIR/.git" ]]; then
    success "Repo already at $REPO_DIR"
    cd "$REPO_DIR"
    git pull --ff-only 2>/dev/null || true
else
    info "Cloning into $REPO_DIR ..."
    mkdir -p "$(dirname "$REPO_DIR")"
    git clone --recurse-submodules "$REPO_URL" "$REPO_DIR"
    cd "$REPO_DIR"
fi

# ── 6. Python venv + magenta-rt ───────────────────────────────────────────────
step "6/8 · Python environment + magenta-rt[mlx]"

if [[ ! -f "$REPO_DIR/.venv/bin/python" ]]; then
    info "Creating venv..."
    uv venv "$REPO_DIR/.venv" --python 3.12
fi

info "Installing magenta-rt[mlx] (this may take a few minutes first time)..."
uv pip install "magenta-rt[mlx]" --python "$REPO_DIR/.venv/bin/python"
success "magenta-rt[mlx] installed"

# ── 7. Download ML models ─────────────────────────────────────────────────────
step "7/8 · Downloading AI model (~2.7 GB)"

source "$REPO_DIR/.venv/bin/activate"

MODEL_PATH="$MAGENTA_DIR/models/${MODEL_NAME}/${MODEL_NAME}.mlxfn"
if [[ -f "$MODEL_PATH" ]]; then
    success "Model already downloaded at $MODEL_PATH"
else
    info "Initialising Magenta resources..."
    mrt models init

    info "Downloading ${MODEL_NAME} weights (~2.7 GB — this will take a while)..."
    mrt models download "$MODEL_NAME"
    success "Model downloaded"
fi

deactivate 2>/dev/null || true

# ── 8. Install / build the app ────────────────────────────────────────────────
step "8/8 · Installing the Jam app"

GH_RELEASE_URL=""   # filled by CI; empty means build from source

# Try pre-built download from GitHub Releases first
install_prebuilt() {
    [[ -z "$GH_RELEASE_URL" ]] && return 1

    local tmpzip
    tmpzip="$(mktemp /tmp/surAIverse-app-XXXXXX.zip)"

    info "Downloading pre-built app from GitHub Releases..."
    if curl -fsSL "$GH_RELEASE_URL" -o "$tmpzip"; then
        info "Installing to ~/Applications..."
        mkdir -p "$HOME/Applications"
        rm -rf "$APP_DEST"
        unzip -q "$tmpzip" -d "$HOME/Applications"
        rm -f "$tmpzip"
        success "App installed from release"
        return 0
    fi
    rm -f "$tmpzip"
    return 1
}

build_from_source() {
    info "Building from source (first time takes 15–30 min)..."
    cd "$REPO_DIR"
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
    source .venv/bin/activate

    if ! command -v cmake &>/dev/null; then
        uv pip install "cmake<3.28" --python .venv/bin/python
    fi

    [[ ! -d examples/node_modules ]] && (cd examples && npm install)

    if [[ ! -f build/CMakeCache.txt ]]; then
        cmake . -B build
    fi
    cmake --build build --target deploy_mrt2_jam -j"$(sysctl -n hw.ncpu)"
    deactivate 2>/dev/null || true
    success "App built successfully"
}

mkdir -p "$HOME/Applications"

if [[ -d "$APP_DEST" ]]; then
    success "App already installed at $APP_DEST"
else
    install_prebuilt || build_from_source
fi

# ── Done ──────────────────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}  surAIverse is ready!  ✨${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "  App:    ${CYAN}${APP_DEST}${NC}"
echo -e "  Models: ${CYAN}${MAGENTA_DIR}/models${NC}"
echo ""
echo -e "  To launch anytime:  ${YELLOW}open \"${APP_DEST}\"${NC}"
echo -e "  Or run:             ${YELLOW}${REPO_DIR}/run_jam.sh${NC}"
echo ""

# Auto-launch
open "$APP_DEST"
