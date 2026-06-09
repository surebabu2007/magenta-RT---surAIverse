<div align="center">

# surAIverse 🎵✨
### AI Music Generation — powered by Magenta RealTime 2

[![YouTube](https://img.shields.io/badge/YouTube-surAIverse-FF0000?style=for-the-badge&logo=youtube&logoColor=white)](https://www.youtube.com/@suraiverse)
[![GitHub](https://img.shields.io/badge/Upstream-magenta%2Fmagenta--realtime-181717?style=for-the-badge&logo=github)](https://github.com/magenta/magenta-realtime)
[![License](https://img.shields.io/badge/License-Apache_2.0-blue?style=for-the-badge)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Apple_Silicon-black?style=for-the-badge&logo=apple)](https://github.com/magenta/magenta-realtime#hardware-requirements)

<br/>

**Real-time AI music generation on your Mac — play a keyboard, type a prompt, hear music instantly.**

[🎬 Watch on YouTube](https://www.youtube.com/@suraiverse) · [⚡ One-click install](#one-click-install) · [🛠 Build from source](#build-from-source) · [🎹 How to use](#how-to-use)

<br/>

</div>

---

## What is surAIverse?

**surAIverse** is a local, offline AI music studio built on top of Google's open-weights [Magenta RealTime 2](https://github.com/magenta/magenta-realtime) model. It runs entirely on your Mac — no cloud, no subscription, no latency.

- 🎹 **Play a keyboard** and the AI generates music live around your notes
- 💬 **Type a text prompt** — *"dreamy ambient pads"*, *"funky jazz piano"* — and it responds in real time
- 🎛 **Jam mode & Solo mode** — accompany yourself or play lead over AI backing
- 🎨 **Animated UI** — colour-reactive prompt display, animated **surAI**verse title
- 📦 **One-click installer** — works on any Apple Silicon Mac (M1 through M4)

> **Model credit:** This project runs [Magenta RealTime 2](https://github.com/magenta/magenta-realtime) by Google DeepMind, released under the Apache 2.0 licence. All model weights and the core inference engine are from the upstream project.

---

## Requirements

| Requirement | Details |
|---|---|
| **Mac chip** | Apple Silicon — M1, M2, M3, or M4 (any variant) |
| **macOS** | 14 Sonoma or later |
| **Xcode** | Full Xcode from the Mac App Store (free, ~15 GB) — **required for Metal GPU shader compilation**. Command Line Tools alone are not enough. |
| **Disk space** | ~20 GB free (Xcode ~15 GB + model weights ~2.7 GB + build ~2 GB) |
| **RAM** | 8 GB minimum; 16 GB+ recommended for `mrt2_base` |
| **Internet** | Needed once for setup; fully offline after that |

> **Why Xcode?** The AI model runs its transformer on the Mac GPU via Apple Metal. Building the app compiles custom Metal GPU shaders, which requires the full Xcode toolchain — not just the Command Line Tools. The installer will guide you through this automatically.

---

## Hardware requirements

**Real-time streaming** requires **Apple Silicon** (M-series, macOS 14+).

| Device | `mrt2_small` (230M) | `mrt2_base` (2.4B) |
|---|:---:|:---:|
| M4 Pro / M4 Max | ✅ | ✅ |
| M3 Max / M2 Max | ✅ | ✅ |
| M2 Pro / M1 Pro | ✅ | ❌ |
| M4 Air / M3 Air / M1 Air | ✅ | ❌ |

> `mrt2_base` requires a **Pro or Max chip** for real-time streaming. All models work offline (non-real-time) on any Apple Silicon Mac.

---

## One-click install

> Requires **macOS 14+**, **Apple Silicon**, and **Xcode** installed from the App Store.

Paste this in Terminal and press Enter:

```bash
curl -fsSL https://raw.githubusercontent.com/surebabu2007/magenta-RT---surAIverse/main/install.sh | bash
```

The script will automatically:
1. Check your Mac (Apple Silicon + macOS 14+)
2. Install Homebrew, Node.js, Python 3.12, `uv` if missing
3. Check for Xcode + Metal compiler (prompts you to install if needed)
4. Clone this repo
5. Set up the Python environment with `magenta-rt[mlx]`
6. Download the AI model weights (~2.7 GB)
7. Download or build the Jam app
8. Launch the app 🎉

> **First run takes ~5–30 minutes** depending on whether a pre-built app is available and your internet speed.

---

## Build from source

If you already have the repo cloned:

```bash
# Clone with submodules
git clone --recurse-submodules https://github.com/surebabu2007/magenta-RT---surAIverse.git
cd surAIverse

# Launch (builds automatically on first run)
./run_jam.sh
```

Or build and launch separately:

```bash
./run_jam.sh build   # build only (~15–30 min first time)
./run_jam.sh         # launch
```

**Prerequisites:**
- macOS 14+ · Apple Silicon
- [Xcode](https://apps.apple.com/app/xcode/id497799835) — full install from the Mac App Store (free). Needed for Metal GPU shader compilation. **Command Line Tools alone are not enough.**
- Node.js, CMake, Python 3.12 (the `run_jam.sh` script installs these via Homebrew/uv if missing)

### Installing Xcode

1. Open the **Mac App Store** → search **Xcode** → click **Get** (it's free, ~15 GB)
2. After installing, open Xcode once so it finishes setup
3. Then run `./run_jam.sh` — the script handles everything else automatically

---

## How to use

### Jam app

| Control | What it does |
|---|---|
| **Type in the prompt box** | Change the musical style in real time |
| **← → arrows** | Cycle through preset prompts |
| **Computer keyboard (A S D F …)** | Play notes like a piano |
| **Jam / Solo toggle** | Accompany mode vs. lead mode |
| **Chaos slider** | Temperature + top-k — more = more surprising |
| **Volume slider** | Output level |
| **Notes / Style sliders** | How strongly MIDI notes and text prompt influence generation |
| **▶ / ⏸ button** | Start / pause generation |
| **↺ button** | Reset model state (new musical idea) |
| **⚙ button** | Advanced settings (buffer size, CFG, etc.) |

---

## What's different in this fork

Compared to the upstream [magenta/magenta-realtime](https://github.com/magenta/magenta-realtime):

| Feature | upstream | surAIverse |
|---|:---:|:---:|
| `run_jam.sh` launch script | ❌ | ✅ |
| Auto-fix corrupted Metal JIT files on launch | ❌ | ✅ |
| Animated **surAI**verse title in UI | ❌ | ✅ |
| One-click `install.sh` installer | ❌ | ✅ |
| GitHub Actions release workflow | ❌ | ✅ |
| Fix TFLite concurrent-invoke crash (SIGABRT) | ❌ | ✅ |
| Periodic Metal GPU buffer cache clearing | ❌ | ✅ |
| Text embedding cache size cap | ❌ | ✅ |

---

## Project structure

```
surAIverse/
├── install.sh              ← one-click installer
├── run_jam.sh              ← build & launch the Jam app
├── examples/
│   └── jam/
│       ├── JamApp.mm       ← native macOS app host
│       ├── JamAppController.mm
│       └── ui/src/
│           ├── App.tsx     ← main React UI
│           └── SurAIverseTitle.tsx ← animated title
├── core/                   ← C++ inference engine (upstream + stability fixes)
├── magenta_rt/             ← Python library (upstream)
└── .github/workflows/
    └── release.yml         ← auto-build + GitHub Release on tag
```

---

## Python quickstart (CLI)

```bash
# Set up Python environment
curl -LsSf https://astral.sh/uv/install.sh | sh
uv venv --python 3.12
source .venv/bin/activate
uv pip install "magenta-rt[mlx]"

# Download models
mrt models init
mrt models download mrt2_base   # ~2.7 GB

# Generate music
mrt mlx generate --prompt "upbeat jazz piano" --duration 8.0 --model=mrt2_base
```

---

## Subscribe & follow

If this project helped you, consider subscribing — I share demos, tutorials, and AI music experiments:

**▶ [youtube.com/@suraiverse](https://www.youtube.com/@suraiverse)**

---

## Credits & licence

- **Model & core engine:** [Magenta RealTime 2](https://github.com/magenta/magenta-realtime) by Google DeepMind — [Apache 2.0](LICENSE)
- **surAIverse additions:** run scripts, animated title, one-click installer, CI workflow, stability & crash fixes

This project is a fork of [magenta/magenta-realtime](https://github.com/magenta/magenta-realtime). All original model weights, C++ inference code, and Python library remain the work of the Magenta team at Google DeepMind.

### Cite the original model

If you use this in research, please cite the upstream work:

```bibtex
@article{gdmlyria2025live,
    title={Live Music Models},
    author={Caillon, Antoine and McWilliams, Brian and Tarakajian, Cassie
            and Simon, Ian and Manco, Ilaria and Engel, Jesse
            and Constant, Noah and Li, Pen and Denk, Timo I.
            and others},
    journal={arXiv:2508.04651},
    year={2025}
}
```

📄 [Full author list & paper](https://arxiv.org/abs/2508.04651)
