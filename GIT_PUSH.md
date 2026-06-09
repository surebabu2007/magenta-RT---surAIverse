# Git Push Checklist — surAIverse

Everything is already committed locally. You just need to push to your own GitHub fork.

---

## Files that will be pushed (changed vs. upstream)

| File | What changed |
|---|---|
| `README.md` | Full rewrite — surAIverse branding, requirements, Xcode note, stability fixes listed |
| `install.sh` | New one-click installer script |
| `run_jam.sh` | Build + launch script with Metal JIT fix and auto-setup |
| `CMakeLists.txt` | Hardened to fail fast if Metal compiler is missing |
| `.gitignore` | Added build logs, app bundles |
| `.github/workflows/release.yml` | GitHub Actions workflow to auto-build and release |
| `core/src/mlx_engine.cpp` | **TFLite mutex fix** (crash fix) + embedding cache cap |
| `core/src/realtime_runner.cpp` | **Metal GPU buffer cache clearing** (session stability) |
| `examples/jam/JamApp.mm` | Minor fix from earlier session |
| `examples/jam/ui/index.html` | Title changed to "surAIverse · Jam" |
| `examples/jam/ui/src/App.tsx` | Animated surAIverse title integrated |
| `examples/jam/ui/src/SurAIverseTitle.tsx` | New — animated title component |
| `examples/jam/ui/src/index.css` | New — title animation styles |
| `examples/package-lock.json` | npm lockfile update |

---

## Push commands

### Option A — Fork first on GitHub (recommended)

1. Go to https://github.com/magenta/magenta-realtime
2. Click **Fork** → name it `surAIverse`
3. Run in terminal:

```bash
cd /Users/spydikondala/Documents/suresh/Megenta/magenta-realtime

# Set your fork as the remote (replace YOUR_USERNAME)
git remote set-url origin https://github.com/YOUR_USERNAME/surAIverse.git

# Update the placeholder in install.sh and README
sed -i '' 's/YOUR_USERNAME/YOUR_ACTUAL_USERNAME/g' README.md
sed -i '' 's/YOUR_USER\/YOUR_REPO/YOUR_ACTUAL_USERNAME\/surAIverse/g' install.sh
git add README.md install.sh
git commit -m "docs: update GitHub username in install links"

# Push everything
git push origin main
```

### Option B — New empty repo on GitHub

1. Go to https://github.com/new → name it `surAIverse` → **do not** add README
2. Run in terminal:

```bash
cd /Users/spydikondala/Documents/suresh/Megenta/magenta-realtime

git remote set-url origin https://github.com/YOUR_USERNAME/surAIverse.git
git push -u origin main
```

---

## Commits that will be pushed (4 total)

```
0418c3e  fix: TFLite concurrency crash, Metal buffer leak, session stability
58dcf34  chore: remove Gradio UI, clean up build logs
e902f54  docs: add surAIverse README with YouTube branding, install guide
b13d573  feat: surAIverse – Jam app, animated title, one-click installer
```

---

## Do NOT push / already in .gitignore

- `build/` — compiled binaries (~2 GB), ignored
- `*.app`, `*.dmg` — app bundles, ignored  
- `.venv/` — Python environment, ignored
- `*.log` — build logs, ignored
- Model weights (stored in `~/Documents/Magenta/`, not in this repo)
