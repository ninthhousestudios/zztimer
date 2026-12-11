"""List strike onsets in a long recording (sharp RMS rises), to pick clip start points.

Usage: python3 -I tool/sounds/find_onsets.py tool/sounds/originals/bells.wav
"""

import subprocess
import sys

import numpy as np

SR = 8000  # analysis rate; onsets don't need full bandwidth
WIN = 0.05  # seconds per RMS window
MIN_RISE_DB = 6.0
MIN_GAP_S = 1.0


def main(path: str) -> None:
    raw = subprocess.run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-i",
            path,
            "-ac",
            "1",
            "-ar",
            str(SR),
            "-f",
            "f32le",
            "-",
        ],
        check=True,
        capture_output=True,
    ).stdout
    x = np.frombuffer(raw, dtype=np.float32)
    n = int(SR * WIN)
    frames = x[: len(x) // n * n].reshape(-1, n)
    db = 20 * np.log10(np.sqrt((frames**2).mean(axis=1)) + 1e-9)
    rise = db[2:] - db[:-2]  # rise[i] compares frame i+2 with frame i

    onsets: list[int] = []
    for i in np.argsort(-rise):
        if rise[i] < MIN_RISE_DB:
            break
        if all(abs(int(i) - j) * WIN > MIN_GAP_S for j in onsets):
            onsets.append(int(i))
    for i in sorted(onsets):
        t = (i + 2) * WIN
        peak = db[i + 2 : i + 12].max()
        print(f"{t:7.2f}s  peak {peak:6.1f} dB  rise {rise[i]:5.1f} dB")


if __name__ == "__main__":
    main(sys.argv[1])
