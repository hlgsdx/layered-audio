#!/usr/bin/env python3
"""Generate and verify the redistributable short audio fixture package.

The module is intentionally inert when imported.  All dependency checks,
filesystem access, synthesis, encoding, and verification are driven by
``main`` so callers can safely import the helper functions in tooling tests.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import wave
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Callable


SCRIPT_PATH = Path(__file__).resolve()
DEFAULT_OUTPUT = SCRIPT_PATH.parent / "audio"
SAMPLE_RATE = 44_100
DURATION_SECONDS = 45.0
SEED = 2_026_0728
CHANNELS = 2
PEAK = 0.24
MANIFEST_NAME = "manifest.json"
README_NAME = "README.md"


@dataclass(frozen=True)
class TrackSpec:
    stem: str
    extension: str
    identity: str
    features: tuple[str, ...]
    use_cases: tuple[str, ...]
    synthesize: Callable[[Any, Any], Any]

    @property
    def filename(self) -> str:
        return f"{self.stem}.{self.extension}"


class FixtureError(RuntimeError):
    """A user-actionable generation or verification failure."""


def add_event(stereo: Any, start_s: float, signal: Any, pan: float, sr: int) -> None:
    start = int(round(start_s * sr))
    if start >= len(stereo):
        return
    end = min(start + len(signal), len(stereo))
    sig = signal[: end - start]
    angle = (pan + 1.0) * math.pi / 4.0
    stereo[start:end, 0] += sig * math.cos(angle)
    stereo[start:end, 1] += sig * math.sin(angle)


def exp_tone(np: Any, freq: float, length_s: float, amp: float, decay: float, sr: int) -> Any:
    n = int(length_s * sr)
    t = np.arange(n, dtype=np.float64) / sr
    env = np.exp(-decay * t)
    attack = np.minimum(1.0, t / 0.008)
    return amp * np.sin(2 * np.pi * freq * t) * env * attack


def sum_padded(np: Any, *signals: Any) -> Any:
    length = max(len(signal) for signal in signals)
    result = np.zeros(length, dtype=np.float64)
    for signal in signals:
        result[: len(signal)] += signal
    return result


def bell(np: Any, freq: float, sr: int, length_s: float = 1.6, amp: float = 0.20) -> Any:
    n = int(length_s * sr)
    t = np.arange(n, dtype=np.float64) / sr
    env = np.exp(-3.5 * t) * np.minimum(1.0, t / 0.004)
    signal = (
        np.sin(2 * np.pi * freq * t)
        + 0.45 * np.sin(2 * np.pi * freq * 2.01 * t)
        + 0.18 * np.sin(2 * np.pi * freq * 3.97 * t)
    )
    return amp * signal / 1.63 * env


def click(np: Any, rng: Any, sr: int, length_s: float = 0.10, amp: float = 0.28) -> Any:
    n = int(length_s * sr)
    t = np.arange(n, dtype=np.float64) / sr
    noise = rng.normal(0.0, 1.0, n)
    high_passed = np.concatenate(([noise[0]], np.diff(noise)))
    env = np.exp(-45 * t)
    resonant = (
        0.9 * np.sin(2 * np.pi * 620 * t)
        + 0.5 * np.sin(2 * np.pi * 930 * t)
        + 0.25 * np.sin(2 * np.pi * 1450 * t)
    )
    signal = 0.30 * high_passed + resonant
    signal /= max(float(np.max(np.abs(signal))), 1e-9)
    return amp * signal * env


def chirp(np: Any, f0: float, f1: float, sr: int, length_s: float = 0.22, amp: float = 0.22) -> Any:
    n = int(length_s * sr)
    t = np.arange(n, dtype=np.float64) / sr
    k = (f1 - f0) / length_s
    phase = 2 * np.pi * (f0 * t + 0.5 * k * t * t)
    envelope = np.sin(np.pi * np.clip(t / length_s, 0, 1)) ** 2
    return amp * np.sin(phase) * envelope


def normalize(np: Any, stereo: Any, peak: float = PEAK) -> Any:
    max_abs = float(np.max(np.abs(stereo)))
    if max_abs > 0:
        stereo = stereo * (peak / max_abs)
    fade_n = int(0.03 * SAMPLE_RATE)
    fade = np.linspace(0.0, 1.0, fade_n)
    stereo[:fade_n] *= fade[:, None]
    stereo[-fade_n:] *= fade[::-1, None]
    return np.clip(stereo, -1.0, 1.0)


def make_low_pulse(np: Any, rng: Any) -> Any:
    del rng
    n = int(SAMPLE_RATE * DURATION_SECONDS)
    stereo = np.zeros((n, CHANNELS), dtype=np.float64)
    for base in np.arange(0.45, DURATION_SECONDS, 2.0):
        thump = sum_padded(
            np,
            exp_tone(np, 110, 0.55, 0.22, 7.0, SAMPLE_RATE),
            exp_tone(np, 55, 0.65, 0.10, 6.0, SAMPLE_RATE),
        )
        add_event(stereo, float(base), thump, 0.0, SAMPLE_RATE)
    return normalize(np, stereo, 0.24)


def make_warm_pad(np: Any, rng: Any) -> Any:
    del rng
    n = int(SAMPLE_RATE * DURATION_SECONDS)
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE
    stereo = np.zeros((n, CHANNELS), dtype=np.float64)
    slow_env = 0.55 + 0.45 * (
        0.5 + 0.5 * np.sin(2 * np.pi * 0.10 * t - np.pi / 2)
    )
    stereo[:, 0] = (
        0.07 * np.sin(2 * np.pi * 220 * t)
        + 0.05 * np.sin(2 * np.pi * 277.18 * t)
        + 0.04 * np.sin(2 * np.pi * 329.63 * t)
    ) * slow_env
    stereo[:, 1] = (
        0.07 * np.sin(2 * np.pi * 220 * t + 0.03)
        + 0.05 * np.sin(2 * np.pi * 277.18 * t + 0.06)
        + 0.04 * np.sin(2 * np.pi * 329.63 * t + 0.09)
    ) * slow_env
    for base in np.arange(1.0, DURATION_SECONDS, 4.0):
        add_event(stereo, float(base), exp_tone(np, 440, 0.65, 0.12, 4.0, SAMPLE_RATE), -0.25, SAMPLE_RATE)
        add_event(stereo, float(base + 0.42), exp_tone(np, 554.37, 0.72, 0.12, 4.0, SAMPLE_RATE), 0.25, SAMPLE_RATE)
    return normalize(np, stereo, 0.22)


def make_glass_chimes(np: Any, rng: Any) -> Any:
    del rng
    n = int(SAMPLE_RATE * DURATION_SECONDS)
    stereo = np.zeros((n, CHANNELS), dtype=np.float64)
    for base in np.arange(0.8, DURATION_SECONDS, 5.0):
        add_event(stereo, float(base), bell(np, 1760, SAMPLE_RATE), -0.55, SAMPLE_RATE)
        add_event(stereo, float(base + 0.34), bell(np, 2093, SAMPLE_RATE), 0.0, SAMPLE_RATE)
        add_event(stereo, float(base + 0.68), bell(np, 2637, SAMPLE_RATE), 0.55, SAMPLE_RATE)
    return normalize(np, stereo, 0.24)


def make_pink_noise(np: Any, rng: Any) -> Any:
    n = int(SAMPLE_RATE * DURATION_SECONDS)
    def pinkish_noise() -> Any:
        white = rng.normal(0.0, 1.0, n)
        spectrum = np.fft.rfft(white)
        frequencies = np.fft.rfftfreq(n, 1.0 / SAMPLE_RATE)
        scale = np.ones_like(frequencies)
        scale[1:] = 1.0 / np.sqrt(frequencies[1:])
        colored = np.fft.irfft(spectrum * scale, n=n)
        colored -= np.mean(colored)
        colored /= max(float(np.std(colored)), 1e-9)
        return colored

    left = pinkish_noise()
    right = pinkish_noise()
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE
    breath = 0.45 + 0.55 * (0.5 + 0.5 * np.sin(2 * np.pi * t / 6.0 - np.pi / 2))
    return normalize(np, np.column_stack((left, right)) * breath[:, None] * 0.07, 0.18)


def make_wood_clicks(np: Any, rng: Any) -> Any:
    n = int(SAMPLE_RATE * DURATION_SECONDS)
    stereo = np.zeros((n, CHANNELS), dtype=np.float64)
    pattern = (0.00, 0.22, 0.44, 1.25, 1.52)
    for base in np.arange(0.5, DURATION_SECONDS, 3.0):
        for index, offset in enumerate(pattern):
            add_event(
                stereo,
                float(base + offset),
                click(np, rng, SAMPLE_RATE),
                -0.45 if index % 2 == 0 else 0.45,
                SAMPLE_RATE,
            )
    return normalize(np, stereo, 0.25)


def make_stereo_beacon(np: Any, rng: Any) -> Any:
    del rng
    n = int(SAMPLE_RATE * DURATION_SECONDS)
    stereo = np.zeros((n, CHANNELS), dtype=np.float64)
    for second in range(int(DURATION_SECONDS)):
        pan = -0.9 if second % 2 == 0 else 0.9
        add_event(stereo, second + 0.20, chirp(np, 760, 1040, SAMPLE_RATE), pan, SAMPLE_RATE)
        if second % 4 == 3:
            add_event(stereo, second + 0.52, chirp(np, 1040, 760, SAMPLE_RATE, 0.18, 0.18), -pan, SAMPLE_RATE)
    return normalize(np, stereo, 0.23)


TRACKS = (
    TrackSpec(
        "track_01_low_pulse", "wav", "Low centered thump every 2 seconds",
        ("low-frequency centered pulse", "short transient with fade"),
        ("track presence", "low-frequency playback", "pause/resume"), make_low_pulse,
    ),
    TrackSpec(
        "track_02_warm_pad", "m4a", "Warm sustained pad plus a two-note motif every 4 seconds",
        ("continuous harmonic bed", "mid-frequency two-note motif"),
        ("continuous playback", "mid-frequency volume changes"), make_warm_pad,
    ),
    TrackSpec(
        "track_03_glass_chimes", "mp3", "Three high glass chimes every 5 seconds, moving left-to-right",
        ("three-note transient motif", "left-to-right stereo movement"),
        ("track presence", "high-frequency playback", "stereo image"), make_glass_chimes,
    ),
    TrackSpec(
        "track_04_pink_noise", "flac", "Continuous breathing pink-ish noise",
        ("continuous noise floor", "six-second amplitude breathing"),
        ("continuous background", "volume floor", "long-running playback"), make_pink_noise,
    ),
    TrackSpec(
        "track_05_wood_clicks", "wav", "Dry 3-then-2 wooden click rhythm every 3 seconds",
        ("five-click repeating rhythm", "alternating stereo panning"),
        ("track presence", "seek and timing perception"), make_wood_clicks,
    ),
    TrackSpec(
        "track_06_stereo_beacon", "mp3", "Alternating left/right chirp every second",
        ("one-second chirp cadence", "alternating stereo routing"),
        ("channel routing", "stereo balance", "track presence"), make_stereo_beacon,
    ),
)


SCENARIO_MAPPINGS = {
    "1": ("track_01_low_pulse.wav",),
    "4": (
        "track_01_low_pulse.wav",
        "track_02_warm_pad.m4a",
        "track_03_glass_chimes.mp3",
        "track_04_pink_noise.flac",
    ),
    "8": (
        "track_01_low_pulse.wav",
        "track_02_warm_pad.m4a",
        "track_03_glass_chimes.mp3",
        "track_04_pink_noise.flac",
        "track_05_wood_clicks.wav",
        "track_06_stereo_beacon.mp3",
        "track_01_low_pulse.wav",
        "track_02_warm_pad.m4a",
    ),
}


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def run_checked(command: list[str], *, stage: str, input_path: Path | None = None) -> str:
    try:
        completed = subprocess.run(
            command,
            check=True,
            capture_output=True,
            text=True,
            input=None,
        )
    except (OSError, subprocess.CalledProcessError) as error:
        detail = getattr(error, "stderr", "") or str(error)
        filename = f" for {input_path}" if input_path is not None else ""
        raise FixtureError(f"{stage}{filename} failed: {detail.strip()}") from error
    return completed.stdout


def tool_version(executable: str, args: list[str]) -> str:
    return run_checked([executable, *args], stage=f"read {executable} version").splitlines()[0]


def check_dependencies() -> tuple[Any, str, str | None, dict[str, str]]:
    try:
        import numpy as np
    except Exception as error:  # pragma: no cover - environment-specific
        raise FixtureError(f"Python/NumPy dependency unavailable: {error}") from error

    ffmpeg = shutil.which("ffmpeg")
    ffprobe = shutil.which("ffprobe")
    if ffmpeg is None:
        raise FixtureError("required FFmpeg tool unavailable: ffmpeg")
    encoders = run_checked([ffmpeg, "-hide_banner", "-encoders"], stage="check FFmpeg encoders")
    required = {
        "aac": " AAC ",
        "flac": " flac ",
        "libmp3lame": " libmp3lame ",
    }
    missing_encoders = [name for name, marker in required.items() if marker not in encoders]
    if missing_encoders:
        raise FixtureError(f"required FFmpeg encoders unavailable: {', '.join(missing_encoders)}")
    versions = {
        "python": platform.python_version(),
        "numpy": np.__version__,
        "ffmpeg": tool_version(ffmpeg, ["-version"]),
        "ffprobe": tool_version(ffprobe, ["-version"]) if ffprobe else "unavailable; ffmpeg metadata fallback",
    }
    return np, ffmpeg, ffprobe, versions


def write_wav(path: Path, stereo: Any) -> None:
    pcm = (stereo * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as handle:
        handle.setnchannels(CHANNELS)
        handle.setsampwidth(2)
        handle.setframerate(SAMPLE_RATE)
        handle.writeframes(pcm.tobytes())


def encode_audio(ffmpeg: str, source_wav: Path, target: Path, extension: str) -> None:
    codec_args = {
        "mp3": ["-c:a", "libmp3lame", "-b:a", "192k", "-write_xing", "0"],
        "m4a": ["-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart"],
        "flac": ["-c:a", "flac"],
    }[extension]
    run_checked(
        [
            ffmpeg,
            "-y",
            "-nostdin",
            "-hide_banner",
            "-loglevel",
            "error",
            "-fflags",
            "+bitexact",
            "-i",
            str(source_wav),
            "-map_metadata",
            "-1",
            "-ar",
            str(SAMPLE_RATE),
            "-ac",
            str(CHANNELS),
            *codec_args,
            str(target),
        ],
        stage=f"encode {extension}",
        input_path=source_wav,
    )


def probe(path: Path, ffprobe: str | None, ffmpeg: str) -> dict[str, Any]:
    if ffprobe is not None:
        output = run_checked(
            [
                ffprobe,
                "-v",
                "error",
                "-select_streams",
                "a:0",
                "-show_entries",
                "format=format_name,duration:stream=codec_name,sample_rate,channels",
                "-of",
                "json",
                str(path),
            ],
            stage="probe metadata",
            input_path=path,
        )
    else:
        try:
            completed = subprocess.run(
                [ffmpeg, "-hide_banner", "-i", str(path), "-f", "null", "-"],
                check=False,
                capture_output=True,
                text=True,
            )
        except OSError as error:
            raise FixtureError(f"probe metadata for {path} failed: {error}") from error
        if completed.returncode != 0:
            raise FixtureError(f"probe metadata for {path} failed: {completed.stderr.strip()}")
        return parse_ffmpeg_probe(completed.stderr, path)
    try:
        data = json.loads(output)
        stream = data["streams"][0]
        return {
            "container": data["format"]["format_name"],
            "codec": stream["codec_name"],
            "duration_seconds": round(float(data["format"]["duration"]), 6),
            "sample_rate_hz": int(stream["sample_rate"]),
            "channels": int(stream["channels"]),
        }
    except (KeyError, IndexError, TypeError, ValueError, json.JSONDecodeError) as error:
        raise FixtureError(f"metadata parse failed for {path}: {error}") from error


def parse_ffmpeg_probe(output: str, path: Path) -> dict[str, Any]:
    container_match = re.search(r"Input #0, (.*?), from", output)
    duration_match = re.search(r"Duration: (\d+):(\d+):(\d+(?:\.\d+)?)", output)
    audio_match = re.search(
        r"Audio: ([^,\s]+).*?, (\d+) Hz, ([^,\n]+?)(?:,|\n)",
        output,
    )
    if container_match is None or duration_match is None or audio_match is None:
        raise FixtureError(f"metadata parse failed for {path}: ffmpeg output was incomplete")
    hours, minutes, seconds = duration_match.groups()
    channel_text = audio_match.group(3).strip()
    channels_match = re.search(r"(\d+) channels?", channel_text)
    channels = int(channels_match.group(1)) if channels_match else {"mono": 1, "stereo": 2}.get(channel_text)
    if channels is None:
        raise FixtureError(f"metadata parse failed for {path}: unknown channel layout {channel_text}")
    return {
        "container": container_match.group(1),
        "codec": audio_match.group(1),
        "duration_seconds": round(int(hours) * 3600 + int(minutes) * 60 + float(seconds), 6),
        "sample_rate_hz": int(audio_match.group(2)),
        "channels": channels,
    }


def decode_to_null(path: Path, ffmpeg: str) -> None:
    run_checked(
        [
            ffmpeg,
            "-v",
            "error",
            "-nostdin",
            "-i",
            str(path),
            "-map",
            "0:a:0",
            "-f",
            "null",
            "-",
        ],
        stage="full decode-to-null",
        input_path=path,
    )


def expected_codec(extension: str) -> tuple[str, str]:
    return {
        "wav": ("wav", "pcm_s16le"),
        "m4a": ("mov,mp4,m4a,3gp,3g2,mj2", "aac"),
        "mp3": ("mp3", "mp3"),
        "flac": ("flac", "flac"),
    }[extension]


def verify_file(path: Path, spec: TrackSpec, ffmpeg: str, ffprobe: str | None) -> dict[str, Any]:
    if not path.is_file():
        raise FixtureError(f"verify file: missing {path}")
    decode_to_null(path, ffmpeg)
    metadata = probe(path, ffprobe, ffmpeg)
    container_family, codec = expected_codec(spec.extension)
    if metadata["container"] != container_family:
        raise FixtureError(f"verify metadata {path}: expected container {container_family}, got {metadata['container']}")
    if metadata["codec"] != codec:
        raise FixtureError(f"verify metadata {path}: expected codec {codec}, got {metadata['codec']}")
    if metadata["sample_rate_hz"] != SAMPLE_RATE or metadata["channels"] != CHANNELS:
        raise FixtureError(f"verify metadata {path}: expected {SAMPLE_RATE}Hz/{CHANNELS}ch, got {metadata}")
    if abs(metadata["duration_seconds"] - DURATION_SECONDS) > 0.1:
        raise FixtureError(f"verify metadata {path}: duration is not approximately {DURATION_SECONDS}s")
    return {
        **metadata,
        "sha256": sha256_file(path),
        "byte_size": path.stat().st_size,
    }


def read_manifest(output: Path) -> dict[str, Any]:
    manifest_path = output / MANIFEST_NAME
    if not manifest_path.is_file():
        raise FixtureError(f"verify manifest: missing {manifest_path}")
    try:
        return json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise FixtureError(f"verify manifest: cannot read {manifest_path}: {error}") from error


def verify_output(output: Path, *, ffmpeg: str, ffprobe: str | None) -> dict[str, Any]:
    manifest = read_manifest(output)
    if manifest.get("schema_version") != 2:
        raise FixtureError("verify manifest: schema_version 2 is required; no files were modified")
    expected_generator = sha256_file(SCRIPT_PATH)
    actual_generator = manifest.get("generator", {}).get("sha256")
    if actual_generator != expected_generator:
        raise FixtureError("verify manifest: generator SHA256 does not match test_assets/generate.py")
    files = {entry.get("file"): entry for entry in manifest.get("files", [])}
    verified = []
    for spec in TRACKS:
        entry = files.get(spec.filename)
        if entry is None:
            raise FixtureError(f"verify manifest: missing entry for {spec.filename}")
        actual = verify_file(output / spec.filename, spec, ffmpeg, ffprobe)
        for field in ("sha256", "byte_size", "container", "codec", "duration_seconds", "sample_rate_hz", "channels"):
            if entry.get(field) != actual[field]:
                raise FixtureError(f"verify manifest: {spec.filename} field {field} is stale")
        verified.append(actual)
    for scenario, mapping in SCENARIO_MAPPINGS.items():
        if manifest.get("player_scenarios", {}).get(scenario) != list(mapping):
            raise FixtureError(f"verify manifest: player_scenarios[{scenario}] is not the approved mapping")
    return {"status": "verified", "output": str(output), "files": verified}


def relative_generator_path() -> str:
    return str(Path("test_assets") / SCRIPT_PATH.name)


def build_manifest(file_metadata: list[dict[str, Any]], versions: dict[str, str]) -> dict[str, Any]:
    by_name = {item["file"]: item for item in file_metadata}
    return {
        "schema_version": 2,
        "generator": {"path": relative_generator_path(), "sha256": sha256_file(SCRIPT_PATH)},
        "reproducibility": {
            "random_seed": SEED,
            "depends_on": "NumPy and FFmpeg versions and encoder implementation",
            "python": versions["python"],
            "numpy": versions["numpy"],
            "ffmpeg": versions["ffmpeg"],
            "ffprobe": versions["ffprobe"],
        },
        "provenance": {
            "type": "fully_programmatic_synthesis",
            "recording": "none",
            "copyright": "Fully synthetic; no third-party source material",
            "license": "CC0-equivalent project-generated test material",
        },
        "specification": {
            "duration_seconds": DURATION_SECONDS,
            "sample_rate_hz": SAMPLE_RATE,
            "channels": CHANNELS,
            "formats": ["WAV", "M4A/AAC", "MP3", "FLAC"],
        },
        "recommended_initial_settings": {"master_volume": 0.55, "track_volume": 0.70},
        "files": [
            {
                "file": spec.filename,
                "sha256": by_name[spec.filename]["sha256"],
                "byte_size": by_name[spec.filename]["byte_size"],
                "container": by_name[spec.filename]["container"],
                "codec": by_name[spec.filename]["codec"],
                "duration_seconds": by_name[spec.filename]["duration_seconds"],
                "sample_rate_hz": by_name[spec.filename]["sample_rate_hz"],
                "channels": by_name[spec.filename]["channels"],
                "sound_features": list(spec.features),
                "test_uses": list(spec.use_cases),
            }
            for spec in TRACKS
        ],
        "player_scenarios": {key: list(value) for key, value in SCENARIO_MAPPINGS.items()},
        "short_fixture_limitations": {
            "duration": "45-second fixtures are for functional compatibility and short integration tests only",
            "excluded_evidence": ["Task 2.5 four-long-track performance baseline", "Task 10.3 one-hour performance evidence"],
        },
    }


def write_readme(path: Path, versions: dict[str, str]) -> None:
    path.write_text(
        f"""# 多音轨播放器测试音频包

这是完全程序化合成的测试素材包，不含第三方录音。每条素材约 45 秒、
44.1kHz、双声道，覆盖 WAV、M4A/AAC、MP3 和 FLAC。生成环境记录在
`manifest.json`；压缩文件的容器字节可重复性依赖 NumPy/FFmpeg 版本和编码器
实现，即使 PCM 等价，也不能推断跨版本 SHA256 相同。

## 安全生成

在项目根目录运行：

```sh
python3 test_assets/generate.py --verify-only
python3 test_assets/generate.py --force
```

默认输出目录由脚本自身位置解析为 `test_assets/audio`，也可使用
`--out /path/to/output` 指定目录。生成器只管理 manifest、README 和明确列出的
六个音频文件；不会递归删除输出目录。若目标文件已经存在，必须显式使用
`--force`；生成会先写入 staging 目录，完整生成、decode 和元数据验证成功后
才替换已知目标文件，替换失败会尽力恢复原文件。`--verify-only` 严格只读，
不会创建 staging、写 manifest 或修改音频。

## 工具版本与验证

- Python：{versions['python']}
- NumPy：{versions['numpy']}
- FFmpeg/ffprobe：见 `manifest.json`
- 必须可用的 FFmpeg encoder：`aac`、`flac`、`libmp3lame`

每个文件都会执行完整 FFmpeg decode-to-null，并验证容器、codec、时长、采样率、
声道、字节大小和 SHA256。缺少依赖或 encoder 时会在任何输出修改前失败，
不会静默降级为 WAV。

## 播放器 fixture 映射

- 1 播放器：`track_01_low_pulse.wav`
- 4 播放器：素材 1–4，各自独立路径
- 8 播放器：素材 1–6，再复用素材 1、2；复用路径不复制二进制文件

具体顺序以 manifest 的 `player_scenarios` 为准。

## 声音特征与用途

1. `track_01_low_pulse.wav`：每 2 秒低频脉冲；轨道存在、暂停/恢复。
2. `track_02_warm_pad.m4a`：持续暖色 pad 与两音 motif；连续播放、音量。
3. `track_03_glass_chimes.mp3`：每 5 秒左到右三连高音；高频、立体声。
4. `track_04_pink_noise.flac`：持续呼吸粉红噪声；背景、音量底噪。
5. `track_05_wood_clicks.wav`：每 3 秒“三下 + 两下”；seek 与节奏感知。
6. `track_06_stereo_beacon.mp3`：左右交替扫频；声道映射和平衡。

45 秒素材只能用于功能兼容性和短集成测试，不能作为 Task 2.5 的四长轨性能
基线，也不能作为 Task 10.3 的一小时性能证据。
""",
        encoding="utf-8",
    )


def ensure_generation_targets_available(output: Path, force: bool) -> None:
    managed_names = {spec.filename for spec in TRACKS} | {MANIFEST_NAME, README_NAME}
    if output.exists() and not output.is_dir():
        raise FixtureError(f"output path is not a directory: {output}")
    existing = sorted(name for name in managed_names if (output / name).exists())
    if existing and not force:
        raise FixtureError(f"refusing to overwrite existing generated files without --force: {', '.join(existing)}")


def commit_staged_files(stage: Path, output: Path, force: bool) -> None:
    names = [spec.filename for spec in TRACKS] + [MANIFEST_NAME, README_NAME]
    backups: dict[str, Path] = {}
    replaced: list[str] = []
    try:
        for name in names:
            target = output / name
            staged = stage / name
            if force and target.exists():
                backup = stage / f".backup-{name}"
                shutil.copy2(target, backup)
                backups[name] = backup
            os.replace(staged, target)
            replaced.append(name)
    except (OSError, shutil.Error) as error:
        for name in reversed(replaced):
            target = output / name
            backup = backups.get(name)
            try:
                if backup is not None and backup.exists():
                    os.replace(backup, target)
                elif target.exists():
                    target.unlink()
            except OSError:
                pass
        raise FixtureError(f"replace staged output failed at {name}: {error}") from error


def generate(output: Path, *, force: bool) -> dict[str, Any]:
    np, ffmpeg, ffprobe, versions = check_dependencies()
    ensure_generation_targets_available(output, force)
    output.parent.mkdir(parents=True, exist_ok=True)
    stage = Path(tempfile.mkdtemp(prefix=f".{output.name}.staging-", dir=output.parent))
    try:
        rng = np.random.default_rng(SEED)
        metadata: list[dict[str, Any]] = []
        for spec in TRACKS:
            source_wav = stage / f"{spec.stem}.source.wav"
            target = stage / spec.filename
            try:
                audio = spec.synthesize(np, rng)
                write_wav(source_wav, audio)
                del audio
                if spec.extension == "wav":
                    source_wav.replace(target)
                else:
                    encode_audio(ffmpeg, source_wav, target, spec.extension)
                    source_wav.unlink()
                metadata.append({"file": spec.filename, **verify_file(target, spec, ffmpeg, ffprobe)})
            except FixtureError:
                raise
            except Exception as error:
                raise FixtureError(f"synthesis/encode failed for {spec.filename}: {error}") from error
        manifest = build_manifest(metadata, versions)
        (stage / MANIFEST_NAME).write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        write_readme(stage / README_NAME, versions)
        # Verify the staged files and generated manifest before touching output.
        staged_verified = verify_output(stage, ffmpeg=ffmpeg, ffprobe=ffprobe)
        output.mkdir(parents=True, exist_ok=True)
        commit_staged_files(stage, output, force)
        return {"status": "generated", "output": str(output), "files": staged_verified["files"]}
    finally:
        for child in sorted(stage.iterdir(), reverse=True):
            if child.is_file() or child.is_symlink():
                child.unlink(missing_ok=True)
        stage.rmdir()


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUTPUT, help="fixture output directory")
    parser.add_argument("--force", action="store_true", help="replace the explicitly managed existing files")
    parser.add_argument("--verify-only", action="store_true", help="verify without any filesystem writes")
    args = parser.parse_args(argv)
    if args.force and args.verify_only:
        parser.error("--force and --verify-only are mutually exclusive")
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    output = args.out.expanduser().resolve()
    try:
        if args.verify_only:
            _, ffmpeg, ffprobe, _ = check_dependencies()
            result = verify_output(output, ffmpeg=ffmpeg, ffprobe=ffprobe)
        else:
            result = generate(output, force=args.force)
    except FixtureError as error:
        print(f"fixture error: {error}", file=sys.stderr)
        return 2
    except Exception as error:  # pragma: no cover - defensive CLI boundary
        print(f"fixture harness error: {error}", file=sys.stderr)
        return 1
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
