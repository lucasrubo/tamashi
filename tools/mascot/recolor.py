"""Gera um tema da Tama-chan recolorindo os quadros de outro tema.

O tema branco/cinza sai do azul: a cor vira luminância (com um leve
clareamento, e quase nada do azul original para não ficar "morto"), e o
alfa fica igual. Os olhos e a boca, escuros, continuam escuros.

Uso: python recolor.py <quadros de origem> <quadros de saída>
Depois: python pack.py <quadros de saída> ../../assets/alma/<tema>
"""
import shutil
import sys
from pathlib import Path

from PIL import Image

src, dst = Path(sys.argv[1]), Path(sys.argv[2])
dst.mkdir(parents=True, exist_ok=True)
shutil.copy(src / "segments.json", dst / "segments.json")

# Luminância -> cinza claro levemente frio; KEEP mantém um fio da cor original.
GAMMA = 0.85
KEEP = 0.08
TINT = (0.97, 0.98, 1.0)

lut = [round(255 * (i / 255) ** GAMMA) for i in range(256)]

for seg_dir in sorted(p for p in src.iterdir() if p.is_dir()):
    out = dst / seg_dir.name
    out.mkdir(exist_ok=True)
    for png in sorted(seg_dir.glob("*.png")):
        img = Image.open(png).convert("RGBA")
        r, g, b, a = img.split()
        gray = Image.merge("RGB", (r, g, b)).convert("L").point(lut)
        tinted = Image.merge("RGB", [gray.point(lambda v, t=t: round(v * t)) for t in TINT])
        mixed = Image.blend(tinted, Image.merge("RGB", (r, g, b)), KEEP)
        Image.merge("RGBA", (*mixed.split(), a)).save(out / png.name)
    print(seg_dir.name)
