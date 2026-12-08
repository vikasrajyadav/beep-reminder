"""Generates the app's sounds. All of them are made here, for this project.

Run from the project root:  python tool/make_sounds.py
Writes 16-bit mono WAV files (iOS notifications cannot play MP3) to
assets/sounds/ (for iOS) and android/app/src/main/res/raw/ (for Android).
"""
import math
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RATE = 44100


def tone(freq, seconds, decay=0.0, partials=((1, 1.0),), level=0.8):
    """A tone with a short fade in and out, optional decay and overtones."""
    n = int(RATE * seconds)
    fade = int(RATE * 0.008)
    total = sum(a for _, a in partials)
    return [
        level * min(1, i / fade, (n - i) / fade) * math.exp(-decay * i / RATE)
        * sum(a * math.sin(2 * math.pi * freq * k * i / RATE) for k, a in partials) / total
        for i in range(n)
    ]


def silence(seconds):
    return [0.0] * int(RATE * seconds)


SOUNDS = {
    # A clear, bell-like beep: D6 with two soft overtones, fading out.
    "beep_single": tone(1175, 0.7, decay=5, partials=((1, 1.0), (2, 0.3), (3, 0.1)), level=1.05),
    "beep_double": tone(1200, 0.18) + silence(0.12) + tone(1200, 0.18),
    "chime": tone(880, 0.35, 5) + tone(660, 0.7, 4),
    "silent": silence(0.3),
}


def main():
    for folder in (ROOT / "assets/sounds", ROOT / "android/app/src/main/res/raw"):
        folder.mkdir(parents=True, exist_ok=True)
        for name, samples in SOUNDS.items():
            with wave.open(str(folder / f"{name}.wav"), "wb") as out:
                out.setnchannels(1)
                out.setsampwidth(2)
                out.setframerate(RATE)
                out.writeframes(b"".join(struct.pack("<h", int(s * 32767)) for s in samples))


if __name__ == "__main__":
    main()
