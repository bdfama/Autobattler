"""Makes the attack sounds of the hero classes: audio/sfx/attack_<class>_<n>.wav.
Run from the project folder: python3 tools/audio/attack_sounds.py"""
import wave
import numpy as np

RATE = 44100
rng = np.random.default_rng(7)


def band_noise(seconds, low, high):
    """Noise whose centre glides from `low` to `high` Hz."""
    n = int(seconds * RATE)
    white = rng.standard_normal(n)
    glide = np.linspace(low, high, n)
    out = np.zeros(n)
    fast = slow = 0.0
    for i in range(n):
        a = min(2 * np.pi * glide[i] / RATE, 0.9)
        fast += a * (white[i] - fast)
        slow += a * 0.35 * (fast - slow)
        out[i] = fast - slow
    return out / np.abs(out).max()


def tone(seconds, start, end, harmonics=(1.0,)):
    n = int(seconds * RATE)
    phase = 2 * np.pi * np.cumsum(np.geomspace(start, end, n)) / RATE
    return sum(h * np.sin(phase * (k + 1)) for k, h in enumerate(harmonics))


def swell(x, peak):
    """Rises to `peak` (share of the length), then dies away."""
    t = np.linspace(0, 1, len(x))
    return x * np.where(t < peak, (t / peak) ** 1.5, np.exp(-6 * (t - peak) / (1 - peak)))


def fade(x, speed):
    t = np.arange(len(x)) / RATE
    return x * np.exp(-t * speed) * np.minimum(t / 0.002, 1)


def mix(*parts):
    """(start in seconds, volume, sound) on top of each other."""
    out = np.zeros(max(int(at * RATE) + len(x) for at, _, x in parts))
    for at, volume, x in parts:
        out[int(at * RATE):int(at * RATE) + len(x)] += volume * x
    return out


def warrior(p):  # A heavy swing with a steel ring.
    return mix((0, .9, swell(band_noise(.2, 700 * p, 3200 * p), .5)), (.1, .22, fade(tone(.3, 1900 * p, 1850 * p, (1, .6, .5)), 16)),
        (.1, .5, fade(tone(.12, 190 * p, 80), 28)))


def sentinel(p):  # A thump of a shield.
    return mix((0, .4, swell(band_noise(.1, 300, 900), .7)), (.06, 1, fade(tone(.25, 150 * p, 48), 15)),
        (.06, .2, fade(tone(.2, 640 * p, 620 * p, (1, .7)), 24)))


def assassin(p):  # Two quick thin cuts.
    return mix((0, .8, swell(band_noise(.09, 2500 * p, 7000 * p), .5)), (.07, .9, swell(band_noise(.1, 3000 * p, 8500 * p), .4)))


def ranger(p):  # A bow string and the arrow.
    return mix((0, .7, fade(tone(.16, 330 * p, 210 * p, (1, .5, .3, .2)), 26)), (.02, .6, swell(band_noise(.2, 3800 * p, 1500), .25)))


def mage(p):  # A small bolt.
    return mix((0, .5, fade(tone(.26, 980 * p, 300 * p, (1, .3)), 11)), (0, .3, swell(band_noise(.24, 1200, 4200), .3)))


def cleric(p):  # A soft bell.
    return mix((0, .5, fade(tone(.4, 784 * p, 784 * p, (1, 0, .3)), 9)), (.05, .35, fade(tone(.35, 1175 * p, 1175 * p), 10)),
        (0, .25, swell(band_noise(.12, 900, 2600), .4)))


for make in (warrior, sentinel, assassin, ranger, mage, cleric):
    for variant, pitch in enumerate((1.0, 1.09)):
        sound = make(pitch)
        end = np.minimum((len(sound) - np.arange(len(sound))) / 400, 1)
        sound = sound * end / np.abs(sound).max() * 0.7
        with wave.open("audio/sfx/attack_%s_%d.wav" % (make.__name__, variant + 1), "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((sound * 32767).astype("<i2").tobytes())
