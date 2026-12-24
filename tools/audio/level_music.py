"""Makes every song equally loud (needs ffmpeg).

  python3 tools/audio/level_music.py          rebuilds audio/music from audio/originals
  python3 tools/audio/level_music.py --check  measures every song, exit code 1 if one is off

audio/originals keeps the untouched recordings; never write there. To add a song that needs
levelling: put the recording in audio/originals and add a line to CURVES.
"""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "audio"
TARGET_LUFS = -16.0
TOLERANCE = 0.7
PEAK_LIMIT = 0.84  # -1.5 dBFS
# Song -> (second, dB) points, straight lines in between. Evens out a song that is much softer in
# one part than in another; after that the whole song is brought to TARGET_LUFS.
CURVES = {
    "menu_1": [],
    "menu_2": [(0, -4), (5.2, -4), (7.0, 14), (124.5, 14), (126.8, 0)],
    "final_boss": [(0, 6), (13.4, 6), (14.0, 0), (142.0, 0), (143.5, 6)],
    "defeat": [],
}
# Rendered songs that no screen plays any more.
UNUSED = {"campfire", "leaderboard", "map_1", "map_2", "map_3", "map_eternal", "prepare", "reward",
          "shop", "victory", "well"}


def curve_filter(points):
    if not points:
        return "anull"
    expr = str(points[-1][1])
    for (t0, g0), (t1, g1) in reversed(list(zip(points, points[1:]))):
        expr = f"if(lt(t,{t1}),{g0}+({g1 - g0})*(t-{t0})/{t1 - t0},{expr})"
    expr = f"if(lt(t,{points[0][0]}),{points[0][1]},{expr})"
    return f"asetnsamples=256,volume='pow(10,({expr})/20)':eval=frame"


def loudness(path, filters="anull"):
    log = subprocess.run(["ffmpeg", "-nostats", "-hide_banner", "-i", path, "-af",
                          filters + ",ebur128", "-f", "null", "-"],
                         capture_output=True, text=True, check=True).stderr
    return float(re.findall(r"I:\s*(-?[\d.]+) LUFS", log)[-1])


def build(song):
    source = ROOT / "originals" / f"{song}.ogg"
    curve = curve_filter(CURVES[song])
    limit = f"alimiter=limit={PEAK_LIMIT}:level=false"
    gain = 0.0
    for _ in range(2):  # The limiter can take a little away, so correct once more.
        gain += TARGET_LUFS - loudness(source, f"{curve},volume={gain}dB,{limit}")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", source, "-map_metadata", "-1", "-af",
                    f"{curve},volume={gain}dB,{limit}", "-ar", "44100", "-c:a", "libvorbis",
                    "-q:a", "6", ROOT / "music" / f"{song}.ogg"], check=True)


def main():
    with ThreadPoolExecutor(4) as pool:
        if "--check" not in sys.argv:
            list(pool.map(build, CURVES))
        songs = sorted(p for p in (ROOT / "music").glob("*.ogg") if p.stem not in UNUSED)
        off = 0
        for song, level in zip(songs, pool.map(loudness, songs)):
            bad = abs(level - TARGET_LUFS) > TOLERANCE
            off += bad
            print(f"{song.stem:16} {level:6.1f} LUFS{'  <- off' if bad else ''}")
    return 1 if off else 0


if __name__ == "__main__":
    sys.exit(main())
