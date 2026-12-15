#!/usr/bin/env python3
"""gamesheet.py <Game>: one image, a row per clip, 6 evenly spaced frames each, labelled."""
import subprocess, sys, os, glob, json
from PIL import Image, ImageDraw
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
game = sys.argv[1]
clips = sorted(glob.glob(f'{root}/clips/{game}/*.mp4'))
cols, tw, th = 6, 320, 180
sheet = Image.new('RGB', (cols * tw, len(clips) * (th + 18)), (40, 40, 40))
d = ImageDraw.Draw(sheet)
for r, c in enumerate(clips):
    dur = float(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', c]))
    d.text((4, r * (th + 18) + 3), f'{os.path.basename(c)}  {dur:.1f}s', fill=(255, 255, 0))
    for k in range(cols):
        t = dur * (k + 0.5) / cols
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-ss', f'{t:.2f}', '-i', c, '-frames:v', '1', '-vf', f'scale={tw}:{th}', '-f', 'image2pipe', '-vcodec', 'bmp', '-'], capture_output=True).stdout
        import io
        sheet.paste(Image.open(io.BytesIO(raw)), (k * tw, r * (th + 18) + 18))
sheet.save(f'{root}/review/{game}.png')
