#!/usr/bin/env python3
"""Turns clips/<Game>/*.mp4 + notes.json into JPEG frame sequences the trailer engine reads.
Each sequence starts at the clip's best moment (pulled earlier if needed to keep 6 s of material)."""
import json, subprocess, shutil, glob, os, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = os.path.join(root, 'trailer', 'frames')
manifest_path = os.path.join(out, 'manifest.json')
os.makedirs(out, exist_ok=True)
manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else {}
only = sys.argv[1:]
for gd in sorted(glob.glob(os.path.join(root, 'clips', '*'))):
    game = os.path.basename(gd)
    if only and game not in only:
        continue
    notes_path = os.path.join(gd, 'notes.json')
    by_file = {n['file']: n for n in json.load(open(notes_path))} if os.path.exists(notes_path) else {}
    cur = json.load(open(os.path.join(root, 'trailer', 'curation.json')))
    notes = []
    for item in cur.get(game, []):   # my own order and framing, best first
        n = dict(by_file.get(item[0], {'file': item[0]}))
        n['file'] = item[0]
        n.update(item[1] if len(item) > 1 else {})
        notes.append(n)
    entries = []
    for k, n in enumerate(notes[:6]):
        src = os.path.join(gd, n['file'])
        if not os.path.exists(src):
            continue
        length = float(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', src]))
        best_in = float(n.get('best_in', 0))
        start = max(0.0, min(best_in, length - 5.0))
        d = f'{game}_{k}'
        dst = os.path.join(out, d)
        shutil.rmtree(dst, ignore_errors=True)
        os.makedirs(dst)
        subprocess.run(['ffmpeg', '-v', 'error', '-ss', f'{start:.3f}', '-i', src, '-t', '6', '-r', '60', '-q:v', '2',
                        '-pix_fmt', 'yuvj420p', os.path.join(dst, '%04d.jpg')], check=True)
        count = len(os.listdir(dst))
        entries.append({'dir': d, 'n': count, 'best_in': 0, 'focus_x': n.get('fx', n.get('focus_x', 0.5)), 'rating': n.get('rating', 0), 'file': n['file'], 'fy': n.get('fy', 0.5), 'zoom': n.get('zoom', 1.0)})
    if entries:
        manifest[game] = entries
    print(game, len(entries))
json.dump(manifest, open(manifest_path, 'w'), indent=1)
