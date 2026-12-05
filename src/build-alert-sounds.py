"""Synthesize two short Storm UI cues without input media."""
from pathlib import Path
import math
import random
import struct
import wave

ROOT = Path(__file__).resolve().parent
RATE = 22050


def heartbeat():
    for index in range(round(RATE * 0.32)):
        seconds = index / RATE
        sample = 0.0
        for start, pitch, weight in ((0.01, 95, 0.64), (0.145, 74, 0.48)):
            age = seconds - start
            if 0 <= age < 0.13:
                window = math.sin(math.pi * age / 0.13) * math.exp(-age * 24)
                phase = math.tau * pitch * age
                sample += weight * window * (math.sin(phase) + 0.25 * math.sin(phase * 2))
        yield sample


def thunder():
    rng = random.Random(7321)
    rumble = 0.0
    duration = 0.43
    for index in range(round(RATE * duration)):
        seconds = index / RATE
        noise = rng.uniform(-1, 1)
        rumble += 0.045 * (noise - rumble)
        attack = min(1, seconds * 160)
        release = max(0, 1 - seconds / duration) ** 2
        tone = math.sin(math.tau * (62 * seconds - 20 * seconds * seconds))
        yield attack * release * (0.31 * tone + 0.95 * rumble)


def write_cues(destination):
    destination.mkdir(parents=True, exist_ok=True)
    for filename, signal in (("heartbeat.wav", heartbeat), ("thunder.wav", thunder)):
        data = bytearray()
        for amplitude in signal():
            sample = round(max(-1, min(1, amplitude)) * 32767)
            data.extend(struct.pack("<h", sample))
        with wave.open(str(destination / filename), "wb") as stream:
            stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            stream.writeframes(data)


if __name__ == "__main__":
    write_cues(ROOT / "staging-companion/EpochModsStormscion/Media/Trackers")
