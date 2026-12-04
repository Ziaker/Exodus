"""Gera index.html: embute (base64) os HTMLs canônicos já com a pintura da silhueta trocada, as 3 silhuetas reais e o adaptador de morte."""
import base64, json, os, re
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
rd = lambda p: open(p, encoding='utf-8').read()

SOURCES = {
  'd124v3': 'docs/vfx_refs/d124_d125/d124_skills_vfx_v3.html',
  'd124v4': 'docs/vfx_refs/d124_d125/d124_skills_vfx_v4.html',
  'mazik5': 'docs/vfx_refs/d220/mazik_batch5_vfx_canon.html',
  'd118r5': 'prototypes/d118-prayers-vfx/round5_esh_seraf.html',
  'd118r3': 'prototypes/d118-prayers-vfx/round3_shalhevet_nogah_lior.html',
  'd142':   'docs/vfx_refs/d142/d142_animal_magics_vfx_canon.html',
}

def sub1(pattern, repl, s, key):
    new, n = re.subn(pattern, repl, s, count=1, flags=re.S)
    assert n == 1, f'{key}: padrão não encontrado: {pattern[:60]}'
    return new

def patch(key, s):
    if key in ('d124v3', 'd124v4', 'mazik5'):
        if key == 'mazik5':
            s = sub1(r"(ctx\.fillStyle = 'rgba\(0,0,0,0\.55\)';\s*ctx\.fillRect\([^;]*\);)", r"if (!__gone(foe)) { \1 }", s, key)
        else:
            s = sub1(r"(ctx\.fillStyle = 'rgba\(0,0,0,0\.55\)';\s*ctx\.beginPath\(\);\s*ctx\.ellipse\([^;]*\);\s*ctx\.fill\(\);)", r"if (!__gone(foe)) { \1 }", s, key)
        s = sub1(r"ctx\.fillStyle = inv \? '#e8ddd0' : '#050208';\s*if \(warpAmp > 0\.3\) \{.*?\} else \{\s*parts\.forEach\(\(\[px, py, pw, ph\]\) => ctx\.fillRect\(x \+ px, y \+ py, pw, ph\)\);\s*\}",
                 "__SIL_DRAW(foe, x, y, inv ? '#e8ddd0' : '#050208', warpAmp);", s, key)
    elif key in ('d118r5', 'd118r3'):
        s = sub1(r"ctx\.fillStyle = flashAlpha > 0\.05 \?[^;]*;\s*(?:ctx\.fillRect\([^;]*\);\s*){5}",
                 "__SIL_DRAW(foe, x, y, flashAlpha > 0.05 ? `rgba(255, 252, 230, ${0.4 + flashAlpha * 0.6})` : '#06030a', 0);\n      ", s, key)
    elif key == 'd142':
        s = sub1(r"(ctx\.fillStyle = 'rgba\(0,0,0,0\.52\)';\s*ctx\.fillRect\([^;]*\);)", r"if (!__gone(foe)) { \1 }", s, key)
        s = sub1(r"ctx\.fillStyle = st\.fill \|\| \(st\.inv \? PAPYRUS : '#050208'\);\s*foeParts\(foe\)\.forEach\([^;]*\);",
                 "__SIL_DRAW(foe, x, y, st.fill || (st.inv ? PAPYRUS : '#050208'), 0);", s, key)
    head = rd(os.path.join(HERE, 'inner_head.js'))
    adapter = rd(os.path.join(HERE, 'inner_adapter.js'))
    assert s.count('<head>') == 1 and s.count('</body>') == 1, key
    s = s.replace('<head>', '<head><script>' + head + '</script>', 1)
    s = s.replace('</body>', '<script>window.__SRCKEY=' + json.dumps(key) + ';</script><script>' + adapter + '</script></body>', 1)
    return s

src_b64 = {}
for k, rel in SOURCES.items():
    src_b64[k] = base64.b64encode(patch(k, rd(os.path.join(ROOT, rel))).encode('utf-8')).decode('ascii')

sil_dir = os.path.join(HERE, 'sil')
meta = json.load(open(os.path.join(sil_dir, 'sil.json')))
uris = ['data:image/png;base64,' + base64.b64encode(open(os.path.join(sil_dir, f'sil{i}.png'), 'rb').read()).decode('ascii') for i in range(3)]

t = rd(os.path.join(HERE, 'template.html'))
t = t.replace('/*__SRC__*/{}', json.dumps(src_b64)).replace('/*__SILS__*/[]', json.dumps(uris)).replace('/*__META__*/[]', json.dumps(meta['picks']))
open(os.path.join(HERE, 'index.html'), 'w', encoding='utf-8').write(t)
print('ok', len(t))
