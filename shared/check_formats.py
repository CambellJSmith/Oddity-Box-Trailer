#!/usr/bin/env python3
"""Checks every cut against the rules in shared/formats.py.

    python3 shared/check_formats.py [style ...]       # edit lengths (fast)
    python3 shared/check_formats.py --renders         # also probe renders/*.mp4

For each cut: edl.json must run LONG min_s..max_s, and a short must exist
(short_edl.json, 30-45 s, 1080x1920, with the logo and QR flagged always-on).
With --renders, the finished MP4s must also have the right size and length.
Exits non-zero if anything is out of spec.
"""
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "shared"))
from formats import END, FLASH, LONG, SHORT, TAIL_S, render_name  # noqa: E402


def edl_len(path):
    e = json.loads(path.read_text())
    return e["total_beats"] * e["beat_frames"] / e["fps"] + TAIL_S, e


def long_shape(e, logos_dir):
    """The long edit opens with a logo flash that settles on the official
    logo, and ends with the official logo + QR together for END['min_s']."""
    out = []
    ev = e["events"]
    f = ev[0].get("flash")
    if ev[0]["kind"] != "open" or not f:
        out.append("long edit does not open with a logo flash (first event needs `flash`)")
    else:
        names = f["logos"]
        if len(set(names[:-1])) < FLASH["min_logos"]:
            out.append(f"flash has fewer than {FLASH['min_logos']} different logos")
        if names[-1] != FLASH["settle"]:
            out.append("flash does not settle on the official logo")
        miss = [x for x in names if not (logos_dir / (x + ".webp")).exists()]
        if miss:
            out.append(f"flash uses missing logos: {miss[:2]}")
        if f["each_s"] > FLASH["max_each_s"] or f["each_s"] * (len(names) - 1) > FLASH["max_total_s"]:
            out.append("logo flash is too slow")
    last = ev[-1]
    secs = last["beats"] * e["beat_frames"] / e["fps"] + TAIL_S
    if last["kind"] != "end" or last.get("logo_qr_from_s") is None:
        out.append("long edit does not end on an `end` event with `logo_qr_from_s`")
    elif secs - last["logo_qr_from_s"] < END["min_s"]:
        out.append(f"logo + QR are together for only {secs - last['logo_qr_from_s']:.1f}s at the end, "
                   f"needs {END['min_s']:.0f}s")
    return out


def short_matches_long(short, long):
    """The short is the long cut re-laid-out: same beats in the same order, and
    every word on screen comes from the long cut."""
    out = []
    lk = [e["kind"] for e in long["events"]]
    sk = [e["kind"] for e in short["events"]]
    allowed = set(lk)
    if sk[0] != "open" or sk[-1] != "end":
        out.append("short must start with `open` and finish on `end`, like the long cut")
    if set(sk) - allowed:
        out.append(f"short has event kinds the long cut doesn't: {sorted(set(sk) - allowed)}")
    # same order of beats: the short's kinds must read as a subsequence of the long's
    it = iter(lk)
    if not all(k in it for k in dict.fromkeys(k for i, k in enumerate(sk) if i == 0 or k != sk[i - 1])):
        out.append("short's beats are in a different order from the long cut's")
    def words(e):
        return {(x.get("text"), tuple(x.get("words", ())), x.get("title"), x.get("tagline"), x.get("color"))
                for x in e["events"]}
    stray = [w for w in words(short) if w not in words(long)]
    if stray:
        out.append(f"short has words/colours the long cut doesn't (e.g. {stray[0]}): reuse the long cut's")
    return out


def logos_transparent():
    """Every logo is a true cut-out, not artwork on a backing box: the four corners
    are transparent and no real share of the border is visibly opaque."""
    import numpy as np
    from PIL import Image
    bad = []
    for f in sorted((ROOT / FLASH["folder"]).glob("*.webp")):
        a = np.asarray(Image.open(f).convert("RGBA"))[..., 3]
        edge = np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]])
        corners = [a[0, 0], a[0, -1], a[-1, 0], a[-1, -1]]
        if max(corners) > 8 or (edge > 8).mean() > 0.25:
            bad.append(f.name)
    return [f"logo has a non-transparent edge (a box): {n}" for n in bad]


def probe(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                          "stream=width,height:format=duration", "-of", "json", str(path)],
                         capture_output=True, text=True, check=True).stdout
    j = json.loads(out)
    return j["streams"][0]["width"], j["streams"][0]["height"], float(j["format"]["duration"])


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    renders = "--renders" in sys.argv
    styles = args or sorted(p.name for p in (ROOT / "cuts").iterdir() if p.is_dir())
    bad = 0
    for msg in logos_transparent():
        print("FAIL assets:", msg)
        bad += 1
    for s in styles:
        cut = ROOT / "cuts" / s
        name = s.capitalize()
        problems = []
        n, le = edl_len(cut / "edl.json")
        problems += long_shape(le, ROOT / FLASH["folder"])
        if not LONG["min_s"] <= n <= LONG["max_s"]:
            problems.append(f"long edit is {n:.1f}s, needs {LONG['min_s']:.0f}-{LONG['max_s']:.0f}s")
        sp = cut / "short_edl.json"
        if not sp.exists():
            problems.append("no short_edl.json (the vertical short is missing)")
        else:
            n2, e = edl_len(sp)
            if not SHORT["min_s"] <= n2 <= SHORT["max_s"]:
                problems.append(f"short is {n2:.1f}s, needs {SHORT['min_s']:.0f}-{SHORT['max_s']:.0f}s")
            if (e.get("width"), e.get("height")) != (SHORT["width"], SHORT["height"]):
                problems.append("short_edl.json is not 1080x1920")
            problems += short_matches_long(e, le)
            if not e.get("hud_always_on"):
                problems.append("short does not declare the logo + QR always on screen")
        if renders:
            for short, spec in ((False, LONG), (True, SHORT)):
                f = ROOT / "renders" / render_name(name, short)
                if not f.exists():
                    problems.append(f"missing render {f.name}")
                    continue
                w, h, d = probe(f)
                if (w, h) != (spec["width"], spec["height"]) or not spec["min_s"] <= d <= spec["max_s"]:
                    problems.append(f"{f.name} is {w}x{h} {d:.1f}s, out of spec")
        print(f"{'FAIL' if problems else 'ok  '} {s}: " + ("; ".join(problems) or "in spec"))
        bad += bool(problems)
    sys.exit(1 if bad else 0)


main()
