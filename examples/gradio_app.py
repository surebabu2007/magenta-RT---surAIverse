#!/usr/bin/env python3
"""Gradio web UI for Magenta RealTime 2 (MLX on Apple Silicon)."""

from __future__ import annotations

import argparse
import concurrent.futures
import logging
import os
import random
import signal
import subprocess
import time

import gradio as gr
import numpy as np

from magenta_rt import MagentaRT2Mlxfn
from magenta_rt import audio
from magenta_rt import paths

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Defaults from the official MRT2 standalone app (examples/common/react_ui/defaultParams.ts)
OFFICIAL_DEFAULTS = {
    "temperature": 1.1,
    "top_k": 50,
    "cfg_musiccoca": 1.6,
    "cfg_notes": 2.4,
    "cfg_drums": 4.0,
}

QUALITY_PRESETS: dict[str, dict[str, float]] = {
    "Official app (recommended)": OFFICIAL_DEFAULTS,
    "Strong prompt match": {
        "temperature": 1.1,
        "top_k": 50,
        "cfg_musiccoca": 5.0,
        "cfg_notes": 0.0,
        "cfg_drums": 4.0,
    },
    "High variety (eval)": {
        "temperature": 1.1,
        "top_k": 128,
        "cfg_musiccoca": 3.0,
        "cfg_notes": 1.0,
        "cfg_drums": 1.0,
    },
}

PROMPT_EXAMPLES = [
    "Dreamy Ambient Pads",
    "Lo-fi Hip Hop Beat",
    "Fast Swing Jazz Clarinet and Guitar",
    "French House Disco Loops Filter Sweeps",
    "Dark Cinematic Soundtrack",
    "Brazilian Samba Batucada Percussion Ensemble",
    "Synthwave",
    "Indian Classical Sitar and Tabla Raga",
    "UK Post-Dubstep String Quartet",
    "Ambient IDM Glitch Beats",
]

LOCAL_HOST = "127.0.0.1"
LOCAL_PORT = 7860

# MLX/Metal GPU work must always run on the same thread.
_mlx_executor = concurrent.futures.ThreadPoolExecutor(
    max_workers=1,
    thread_name_prefix="magenta-mlx",
)
_model_cache: dict[str, MagentaRT2Mlxfn] = {}


def available_models() -> list[str]:
    models_dir = paths.models_dir()
    if not models_dir.is_dir():
        return [paths.DEFAULT_MODEL_NAME]
    names = sorted(
        p.name
        for p in models_dir.iterdir()
        if p.is_dir() and (p / f"{p.name}.mlxfn").is_file()
    )
    return names or [paths.DEFAULT_MODEL_NAME]


def _pids_listening_on_port(port: int) -> list[int]:
    result = subprocess.run(
        ["lsof", "-ti", f"tcp:{port}", "-sTCP:LISTEN"],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode != 0:
        return []
    return [int(pid) for pid in result.stdout.split() if pid.strip().isdigit()]


def release_port(port: int) -> None:
    """Stop any process listening on port so this app can bind to it."""
    for sig in (signal.SIGTERM, signal.SIGKILL):
        pids = _pids_listening_on_port(port)
        if not pids:
            return
        logger.info("Port %d in use by PID(s) %s; stopping them.", port, pids)
        for pid in pids:
            try:
                os.kill(pid, sig)
            except ProcessLookupError:
                pass
        time.sleep(0.5 if sig == signal.SIGTERM else 0.2)

    remaining = _pids_listening_on_port(port)
    if remaining:
        raise OSError(
            f"Could not free port {port}; still held by PID(s) {remaining}"
        )


def _get_model(model_name: str) -> MagentaRT2Mlxfn:
    """Load/cache model. Must only be called on the dedicated MLX thread."""
    if model_name not in _model_cache:
        logger.info("Loading model %s (first load may take ~30s)...", model_name)
        _model_cache[model_name] = MagentaRT2Mlxfn(size=model_name)
    return _model_cache[model_name]


def _to_gradio_audio(samples: np.ndarray) -> np.ndarray:
    """Convert model float audio to int16 for Gradio playback (no auto-convert warning)."""
    clipped = np.clip(samples, -1.0, 1.0)
    return (clipped * 32767.0).astype(np.int16)


def apply_preset(preset_name: str):
    preset = QUALITY_PRESETS.get(preset_name, OFFICIAL_DEFAULTS)
    return (
        preset["temperature"],
        preset["top_k"],
        preset["cfg_musiccoca"],
        preset["cfg_notes"],
        preset["cfg_drums"],
    )


def _resolve_style_embedding(
    mrt: MagentaRT2Mlxfn,
    prompt: str,
    style_audio_path: str | None,
    seed: int,
) -> tuple[object, int]:
    if style_audio_path:
        style_wav = audio.Waveform.from_file(style_audio_path)
        return mrt.embed_style(style_wav, use_mapper=False), seed

    mapper_seed = random.randint(0, 2**31 - 1) if seed < 0 else int(seed)
    return mrt.embed_style(prompt, use_mapper=True, seed=mapper_seed), mapper_seed


def _generate_on_mlx_thread(
    prompt: str,
    model_name: str,
    duration: float,
    temperature: float,
    top_k: float,
    cfg_musiccoca: float,
    cfg_notes: float,
    cfg_drums: float,
    seed: int,
    style_audio_path: str | None,
) -> tuple[np.ndarray, int, float, float, int, int]:
    """Run inference on the dedicated MLX thread."""
    mrt = _get_model(model_name)
    mrt.temperature = float(temperature)
    mrt.top_k = int(top_k)
    mrt.cfg_musiccoca = float(cfg_musiccoca)
    mrt.cfg_notes = float(cfg_notes)
    mrt.cfg_drums = float(cfg_drums)

    embedding, used_seed = _resolve_style_embedding(
        mrt, prompt, style_audio_path, seed
    )
    frames = max(1, int(duration * 25))

    start = time.time()
    wav, _ = mrt.generate(style=embedding, frames=frames)
    elapsed = time.time() - start

    samples = np.array(wav.samples, copy=True)
    return samples, wav.sample_rate, elapsed, duration, frames, used_seed


def generate_music(
    prompt: str,
    model_name: str,
    duration: float,
    temperature: float,
    top_k: float,
    cfg_musiccoca: float,
    cfg_notes: float,
    cfg_drums: float,
    seed: float,
    style_audio,
):
    prompt = (prompt or "").strip()
    style_audio_path = style_audio if isinstance(style_audio, str) and style_audio else None

    if not prompt and not style_audio_path:
        raise gr.Error("Enter a text prompt and/or upload a short reference audio clip.")

    if model_name not in available_models():
        raise gr.Error(
            f"Model '{model_name}' is not downloaded. Run: mrt models download {model_name}"
        )

    future = _mlx_executor.submit(
        _generate_on_mlx_thread,
        prompt,
        model_name,
        duration,
        temperature,
        top_k,
        cfg_musiccoca,
        cfg_notes,
        cfg_drums,
        int(seed),
        style_audio_path,
    )
    try:
        samples, sample_rate, elapsed, duration, frames, used_seed = future.result()
    except Exception as exc:
        logger.exception("Generation failed")
        raise gr.Error(f"Generation failed: {exc}") from exc

    steps_per_sec = frames / elapsed if elapsed > 0 else 0.0

    timestamp = time.strftime("%Y%m%d_%H%M%S")
    label = prompt or "audio_reference"
    safe_prompt = "".join(c if c.isalnum() else "_" for c in label[:40]).strip("_")
    out_path = paths.outputs_dir() / f"gradio_{model_name}_{safe_prompt}_{timestamp}.wav"
    audio.Waveform(samples, sample_rate).write(str(out_path))

    status = (
        f"Generated **{duration:.1f}s** of audio in **{elapsed:.1f}s** "
        f"({steps_per_sec:.1f} steps/s). Seed: **{used_seed}**. "
        f"Saved to `{out_path}`."
    )
    return (sample_rate, _to_gradio_audio(samples)), status


def build_ui(default_model: str) -> gr.Blocks:
    models = available_models()
    if default_model not in models:
        default_model = models[0]

    with gr.Blocks(title="Magenta RealTime 2") as demo:
        gr.Markdown(
            "# Magenta RealTime 2\n"
            "This UI generates **offline clips** from text (and optional audio reference). "
            "The official **standalone / Jam apps** stream continuously and support MIDI — "
            "they often sound more cohesive for live use.\n\n"
            "**Tips for better results:** use specific prompts (genre + instruments + mood), "
            "try the **Official app** preset, generate again with a new seed for variation, "
            "or upload a short reference clip."
        )

        with gr.Row():
            prompt = gr.Textbox(
                label="Prompt",
                placeholder="e.g. Fast Swing Jazz Clarinet and Guitar",
                lines=2,
                scale=3,
            )
            model = gr.Dropdown(
                label="Model",
                choices=models,
                value=default_model,
                scale=1,
            )

        style_audio = gr.Audio(
            label="Optional style reference (5–15s clip)",
            type="filepath",
        )

        with gr.Row():
            preset = gr.Dropdown(
                label="Quality preset",
                choices=list(QUALITY_PRESETS.keys()),
                value="Official app (recommended)",
            )
            duration = gr.Slider(
                label="Duration (seconds)",
                minimum=4,
                maximum=60,
                step=1,
                value=16,
            )
            seed = gr.Number(
                label="Seed (-1 = random each time)",
                value=-1,
                precision=0,
            )

        with gr.Row():
            temperature = gr.Slider(
                label="Temperature",
                minimum=0.5,
                maximum=2.0,
                step=0.1,
                value=OFFICIAL_DEFAULTS["temperature"],
            )
            top_k = gr.Slider(
                label="Top-k",
                minimum=1,
                maximum=128,
                step=1,
                value=OFFICIAL_DEFAULTS["top_k"],
            )

        with gr.Accordion("Advanced guidance", open=False):
            cfg_musiccoca = gr.Slider(
                label="Style strength (MusicCoCa CFG)",
                minimum=0.0,
                maximum=7.0,
                step=0.1,
                value=OFFICIAL_DEFAULTS["cfg_musiccoca"],
                info="Higher = follows prompt more closely. Official app uses 1.6.",
            )
            cfg_notes = gr.Slider(
                label="Notes strength (CFG)",
                minimum=0.0,
                maximum=7.0,
                step=0.1,
                value=OFFICIAL_DEFAULTS["cfg_notes"],
                info="Mainly affects MIDI/note control in the Jam app.",
            )
            cfg_drums = gr.Slider(
                label="Drums strength (CFG)",
                minimum=0.0,
                maximum=7.0,
                step=0.1,
                value=OFFICIAL_DEFAULTS["cfg_drums"],
            )

        generate_btn = gr.Button("Generate", variant="primary")
        status = gr.Markdown()
        audio_out = gr.Audio(label="Generated music", type="numpy")

        gr.Examples(
            examples=[[ex] for ex in PROMPT_EXAMPLES],
            inputs=[prompt],
            label="Example prompts (from official app)",
        )

        preset.change(
            fn=apply_preset,
            inputs=[preset],
            outputs=[temperature, top_k, cfg_musiccoca, cfg_notes, cfg_drums],
        )

        generate_btn.click(
            fn=generate_music,
            inputs=[
                prompt,
                model,
                duration,
                temperature,
                top_k,
                cfg_musiccoca,
                cfg_notes,
                cfg_drums,
                seed,
                style_audio,
            ],
            outputs=[audio_out, status],
        )

    return demo


def main():
    parser = argparse.ArgumentParser(description="Magenta RealTime 2 Gradio UI")
    parser.add_argument(
        "--model",
        default=paths.DEFAULT_MODEL_NAME,
        help="Default model shown in the UI dropdown.",
    )
    args = parser.parse_args()

    release_port(LOCAL_PORT)

    demo = build_ui(default_model=args.model)
    demo.queue(default_concurrency_limit=1)
    print(f"Local UI only: http://{LOCAL_HOST}:{LOCAL_PORT}")
    demo.launch(
        server_name=LOCAL_HOST,
        server_port=LOCAL_PORT,
        share=False,
        quiet=True,
    )


if __name__ == "__main__":
    main()
