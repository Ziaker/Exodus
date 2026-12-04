"""Porta de PlayableHud.set_opponent_sprites (silhueta sólida) e sorteia 3 battlers de tamanhos diferentes."""
import os, random, sys, json
import numpy as np
from PIL import Image
from collections import deque

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
D = os.path.join(ROOT, 'assets', 'graphics', 'battlers')

def flood_outside(mask_blocked):
    h, w = mask_blocked.shape
    out = np.zeros((h, w), bool)
    dq = deque()
    for x in range(w):
        dq.append((x, 0)); dq.append((x, h - 1))
    for y in range(h):
        dq.append((0, y)); dq.append((w - 1, y))
    while dq:
        x, y = dq.pop()
        if x < 0 or y < 0 or x >= w or y >= h or out[y, x] or mask_blocked[y, x]:
            continue
        out[y, x] = True
        dq.extend(((x+1, y), (x-1, y), (x, y+1), (x, y-1)))
    return out

def silhouette(path):
    im = Image.open(path).convert('RGBA')
    a = np.array(im).astype(np.float32) / 255.0
    h, w = a.shape[:2]
    framed = a[0, 0, 3] > 0.15 or a[h-1, w-1, 3] > 0.15
    if framed and w > 8 and h > 8:
        a = a[2:h-2, 2:w-2].copy()
    h, w = a.shape[:2]
    corners = [a[0, 0, 3], a[0, w-1, 3], a[h-1, 0, 3], a[h-1, w-1, 3]]
    if sum(1 for c in corners if c < 0.15) < 3:
        bg = a[0, 0, :3].copy()
        tol = 0.06
        same = (a[..., 3] < 0.15) | (np.abs(a[..., :3] - bg).max(axis=2) <= tol)
        outside = flood_outside(~same)
        a[outside] = 0
    ys, xs = np.where(a[..., 3] > 0)
    if len(xs) == 0:
        return None
    a = a[ys.min():ys.max()+1, xs.min():xs.max()+1]
    opaque = a[..., 3] > 0
    outside = flood_outside(opaque)
    sil = ~outside
    # strip_frame_lines (só moldura VX)
    if framed:
        for y in range(min(4, sil.shape[0])):
            if sil[y].mean() > 0.8:
                sil[y] = False
    ys, xs = np.where(sil)
    if len(xs) == 0:
        return None
    sil = sil[ys.min():ys.max()+1, xs.min():xs.max()+1]
    out = np.zeros(sil.shape + (4,), np.uint8)
    out[sil] = (255, 255, 255, 255)
    return Image.fromarray(out, 'RGBA')

if __name__ == '__main__':
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else random.randrange(1 << 30)
    rnd = random.Random(seed)
    files = sorted(f for f in os.listdir(D) if f.endswith('.png'))
    pool = []
    for f in rnd.sample(files, 200):
        s = silhouette(os.path.join(D, f))
        if s is not None and s.size[0] >= 24 and s.size[1] >= 24:
            pool.append((f, s))
    small = [p for p in pool if 64 <= p[1].size[1] <= 110]
    mid = [p for p in pool if 120 <= p[1].size[1] <= 145]
    large = [p for p in pool if p[1].size[1] >= 158]
    picks = [rnd.choice(small), rnd.choice(mid), rnd.choice(large)]
    meta = []
    for i, (f, s) in enumerate(picks):
        s.save(os.path.join(os.path.dirname(__file__), 'sil', f'sil{i}.png'))
        meta.append({'file': f, 'w': s.size[0], 'h': s.size[1]})
    json.dump({'seed': seed, 'picks': meta}, open(os.path.join(os.path.dirname(__file__), 'sil', 'sil.json'), 'w'), indent=1)
    print(json.dumps({'seed': seed, 'picks': meta}))
