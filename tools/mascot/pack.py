"""Junta os PNGs de cada marcador num WebP animado com transparência.

Recorta todas as animações pelo mesmo retângulo (a união do que aparece em
todos os quadros), para a Alma não mudar de lugar ao trocar de animação.

Uso: python pack.py <pasta dos quadros> <pasta de saída>
"""
import json
import sys
import time
from pathlib import Path

from PIL import Image, ImageChops, ImageMath

frames_dir, out_dir = Path(sys.argv[1]), Path(sys.argv[2])
meta = json.loads((frames_dir / "segments.json").read_text(encoding="utf-8"))
out_dir.mkdir(parents=True, exist_ok=True)
duration = round(1000 / meta["fps"])

# Ignora o halo quase invisível nas bordas ao medir o recorte.
box = None
for seg in meta["segments"]:
    for p in sorted((frames_dir / seg["name"]).glob("*.png")):
        alpha = Image.open(p).getchannel("A").point(lambda a: 255 if a > 60 else 0)
        b = alpha.getbbox()
        if b:
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]),
                                         max(box[2], b[2]), max(box[3], b[3]))
meta["crop"] = list(box)
meta["width"], meta["height"] = box[2] - box[0], box[3] - box[1]
print(f"recorte {box} -> {meta['width']}x{meta['height']}")

# Esfuma o halo numa elipse inscrita no recorte: o halo encosta na borda do
# quadro renderizado e, cortado reto, viraria um retângulo visível.
w, h = meta["width"], meta["height"]
ramp = Image.new("L", (w, h), 0)
px = ramp.load()
for y in range(h):
    for x in range(w):
        r = (((x + 0.5) / w - 0.5) / 0.5) ** 2 + (((y + 0.5) / h - 0.5) / 0.5) ** 2
        r = r ** 0.5
        t = min(1.0, max(0.0, (1.0 - r) / 0.35))  # 1 até r=0.65, 0 em r=1
        px[x, y] = round(255 * t * t * (3 - 2 * t))


def feathered(img):
    r, g, b, a = img.split()
    return Image.merge("RGBA", (r, g, b, ImageChops.multiply(a, ramp)))


# Loops de repouso: o desenho segue um relógio contínuo com frequências que
# não fecham ciclo no trecho, então o último quadro não emenda no primeiro.
# Os últimos LOOP_FADE quadros são misturados aos primeiros e saem do fim.
LOOPS = {"respira", "soneca", "curioso", "danca"}
LOOP_FADE = 20


def mix(a, b, t):
    """Mistura dois RGBA com alfa pré-multiplicado (t=0 -> a, t=1 -> b)."""
    ra, ga, ba, aa = a.split()
    rb, gb, bb, ab = b.split()
    k = round(t * 1000)
    alpha = ImageMath.unsafe_eval(f"(x * {1000 - k} + y * {k}) / 1000", x=aa, y=ab)
    bands = [ImageMath.unsafe_eval(
        f"convert((ca * aa * {1000 - k} + cb * ab * {k}) / max(al * 1000, 1), 'L')",
        ca=ca, cb=cb, aa=aa, ab=ab, al=alpha) for ca, cb in ((ra, rb), (ga, gb), (ba, bb))]
    return Image.merge("RGBA", (*bands, ImageMath.unsafe_eval("convert(x, 'L')", x=alpha)))


def seamless(frames):
    n = len(frames)
    head = [mix(frames[n - LOOP_FADE + i], frames[i], (i + 1) / (LOOP_FADE + 1))
            for i in range(LOOP_FADE)]
    return head + frames[LOOP_FADE:n - LOOP_FADE]


for seg in meta["segments"]:
    start = time.time()
    paths = sorted((frames_dir / seg["name"]).glob("*.png"))
    frames = [feathered(Image.open(p).convert("RGBA").crop(box)) for p in paths]
    if seg["name"] in LOOPS:
        frames = seamless(frames)
    target = out_dir / f"{seg['name']}.webp"
    frames[0].save(target, save_all=True, append_images=frames[1:], duration=duration,
                   loop=0, quality=85, method=4, alpha_quality=90)
    print(f"{target.name}: {len(frames)} quadros, {target.stat().st_size // 1024} KB, "
          f"{time.time() - start:.1f}s", flush=True)

(out_dir / "segments.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
