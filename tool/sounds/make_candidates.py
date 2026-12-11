"""Cut, trim and normalise chime candidates into assets/sounds/*.ogg.

Originals are CC0 downloads from freesound.org and are not committed (bells.wav is
~60 MB). Download them into tool/sounds/originals/ under the names below, then run:

    python3 -I tool/sounds/make_candidates.py

Every output is mono Ogg Vorbis (Android decodes it natively), loudness-matched to
TARGET_LUFS with sample peaks capped at PEAK_CAP_DB, with a short fade-in to avoid a
click and a fade-out ending exactly at the clip end.
"""

import json
import re
import subprocess
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ORIGINALS = ROOT / "tool" / "sounds" / "originals"
OUT = ROOT / "assets" / "sounds"

TARGET_LUFS = -18.0
PEAK_CAP_DB = -1.0
SAMPLE_RATE = 48000
FADE_IN_S = 0.01

SOURCES = {
    "bells.wav": "https://freesound.org/people/Garuda1982/sounds/426642/",
    "nit-notify.wav": "https://freesound.org/people/wikbeats/sounds/210460/",
    "notification7.ogg": "https://freesound.org/people/melokacool/sounds/616699/",
    "notify1.wav": "https://freesound.org/people/TheArbuzikYT/sounds/840284/",
    "three-notfiy.mp3": "https://freesound.org/people/eqylizer/sounds/624599/",
}


@dataclass(frozen=True)
class Clip:
    out: str
    src: str
    start: float
    dur: float | None  # None = to end of source
    fade_out: float


# bells.wav is a church bell struck every ~2.2 s (onsets via find_onsets.py). Clips
# from mid-sequence end before the next strike; the last strike at 204.0 s rings out
# undisturbed, so the longer single-strike clips come from there.
CLIPS = [
    Clip("bells-2s.ogg", "bells.wav", 4.15, 2.0, 0.5),  # one strike; next is at 6.40
    Clip("bells-3s.ogg", "bells.wav", 203.95, 3.0, 1.0),  # final strike, cut early
    Clip("bells-5s.ogg", "bells.wav", 203.95, 5.0, 2.0),  # final strike, longer ring
    Clip("bells-5s-double.ogg", "bells.wav", 201.80, 5.0, 1.5),  # last two strikes
    # Audible tail is over by ~2.3 s; the rest of the 3.67 s file is silence.
    Clip("nit-notify.ogg", "nit-notify.wav", 0.0, 2.4, 0.3),
    Clip("notification7.ogg", "notification7.ogg", 0.0, None, 0.05),
    Clip("notify1.ogg", "notify1.wav", 0.0, None, 0.05),
    Clip("three-notify.ogg", "three-notfiy.mp3", 0.0, None, 0.05),
]


def ffmpeg(*args: str) -> str:
    return subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-y", *args],
        check=True,
        capture_output=True,
        text=True,
    ).stderr


def duration(path: Path) -> float:
    out = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "json",
            str(path),
        ],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    return float(json.loads(out)["format"]["duration"])


def measure(path: Path) -> tuple[float, float]:
    """Integrated loudness (LUFS) and sample peak (dBFS)."""
    log = ffmpeg("-i", str(path), "-af", "ebur128=peak=sample", "-f", "null", "-")
    summary = log[log.rindex("Summary:") :]
    lufs = float(re.search(r"I:\s+(-?[\d.]+) LUFS", summary).group(1))
    peak = float(re.search(r"Peak:\s+(-?[\d.]+) dBFS", summary).group(1))
    return lufs, peak


def render(clip: Clip) -> None:
    src = ORIGINALS / clip.src
    dur = clip.dur if clip.dur is not None else duration(src) - clip.start
    tmp = OUT / f".{clip.out}.wav"
    shape = (
        f"afade=t=in:d={FADE_IN_S},"
        f"afade=t=out:st={dur - clip.fade_out:.3f}:d={clip.fade_out}"
    )
    ffmpeg(
        "-ss", str(clip.start), "-t", f"{dur:.3f}", "-i", str(src),
        "-ac", "1", "-ar", str(SAMPLE_RATE), "-af", shape, "-c:a", "pcm_f32le", str(tmp),
    )  # fmt: skip
    lufs, peak = measure(tmp)
    gain = min(TARGET_LUFS - lufs, PEAK_CAP_DB - peak)
    ffmpeg(
        "-i", str(tmp), "-af", f"volume={gain:.2f}dB",
        "-c:a", "libvorbis", "-q:a", "6", str(OUT / clip.out),
    )  # fmt: skip
    tmp.unlink()
    out_lufs, out_peak = measure(OUT / clip.out)
    print(f"{clip.out:22} {dur:5.2f}s  {out_lufs:6.1f} LUFS  peak {out_peak:5.1f} dBFS")


def main() -> None:
    missing = [name for name in SOURCES if not (ORIGINALS / name).exists()]
    if missing:
        raise SystemExit(
            "missing originals in tool/sounds/originals/:\n"
            + "\n".join(f"  {name}  <- {SOURCES[name]}" for name in missing)
        )
    OUT.mkdir(parents=True, exist_ok=True)
    for clip in CLIPS:
        render(clip)


if __name__ == "__main__":
    main()
